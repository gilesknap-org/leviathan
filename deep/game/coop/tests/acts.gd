extends Node
# The acts that coop/tests/pair.gd plays. Each runs in both games at once.

var side: SceneTree
var host: bool:
	get: return side.who == "host"
var me: CoopPlayer:
	get: return level.player as CoopPlayer if is_instance_valid(Game.level) else null
var partner: CoopPartner:
	get: return Coop.people.partner
var level: Level:
	get: return Game.level as Level

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# ---- tools -------------------------------------------------------------

func check(ok: bool, what: String) -> bool:
	print("%s %s: %s" % ["ok  " if ok else "FAIL", side.act, what] + ("" if ok else " [at %.1f s]" % (Time.get_ticks_msec() / 1000.0)))
	return ok

func note(what: String) -> void:
	print("note %s: %s" % [side.act, what])

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func until(what: Callable, longest := 8.0) -> bool:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < longest * 1000.0:
		if what.call():
			return true
		await get_tree().process_frame
	return what.call()

## Both arrive here before either goes on.
func meet(name_: String) -> void:
	var here := "%s_%s" % [side.act, name_]
	var role := "host" if host else "guest"
	var other := "guest" if host else "host"
	FileAccess.open(side.folder.path_join(here + "." + role), FileAccess.WRITE).store_string("x")
	if not await until(func() -> bool: return FileAccess.file_exists(side.folder.path_join(here + "." + other)), 45.0):
		check(false, "the other side never came to '%s'" % name_)

## Show each other `mine` and return theirs.
func swap(name_: String, mine: Dictionary) -> Dictionary:
	var role := "host" if host else "guest"
	var other := "guest" if host else "host"
	var base: String = side.folder.path_join("%s_%s_note." % [side.act, name_])
	var file := FileAccess.open(base + role + ".tmp", FileAccess.WRITE)
	file.store_var(mine)
	file.close()
	DirAccess.rename_absolute(base + role + ".tmp", base + role)
	if not await until(func() -> bool: return FileAccess.file_exists(base + other), 45.0):
		check(false, "no notes from the other side for '%s'" % name_)
		return {}
	return FileAccess.open(base + other, FileAccess.READ).get_var()

func key(code: Key, on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = on
	Input.parse_input_event(event)

func hold(code: Key, time: float) -> void:
	key(code, true)
	await wait(time)
	key(code, false)
	await wait(0.05)

func face(at: Vector3) -> void:
	var to := at - me.view.aim_origin()
	me.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

## Walk there on foot, in a straight line.
func walk(to: Vector3, near := 0.5, longest := 14.0) -> bool:
	key(KEY_W, true)
	var start := level
	var there := await until(func() -> bool:
		if not is_instance_valid(level) or level != start or not me:
			return true
		var way := (to - me.global_position) * Vector3(1, 0, 1)
		if way.length() > 0.05:
			me.view.set_facing(atan2(-way.x, -way.z))
		return way.length() < near, longest)
	key(KEY_W, false)
	if not is_instance_valid(start) or level != start:
		return check(false, "the level went away while walking to %s" % to)
	if not there:
		var by := me.get_last_slide_collision()
		check(false, "walks to %s; stuck at %s against %s, control %s, menu %s, mode %d, way %s" % [to, me.global_position,
			by.get_collider() if by else null, me.controlled, me.in_menu, me.motor.mode, me.velocity])
	await wait(0.2)
	return there

## Look at a thing and press the button for as long as it needs.
func press(thing: Node3D) -> void:
	face(thing.use_point())
	await until(func() -> bool: return me.interact.target == thing, 2.0)
	if me.interact.target != thing:
		check(false, "%s cannot be used from %s; in view is %s" % [thing.name, me.global_position, me.interact.target])
		return
	await hold(KEY_E, float(thing.hold_time) + 0.15)

## Everything both must agree about.
func digest() -> Dictionary:
	var items: Dictionary = level.save_state().items
	var open := {}
	for d: Door in level.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Door):
		open[String(d.name)] = [d.is_open, d.sealed]
	var fights := {}
	for z in level.find_children("*", "Area3D", true, false):
		if z is EncounterZone:
			fights[String(z.name)] = [z.running, z.done]
	# What a player has been told is their own affair.
	var flags := {}
	for f: String in Game.flags:
		if not f.begins_with("hint_"):
			flags[f] = Game.flags[f]
	return {items = items, doors = open, flags = flags, objective = Game.objective, weapons = Game.loadout.weapons.duplicate(),
		amber = Game.loadout.amber, keys = Game.loadout.keys.duplicate(), level = Game.level_id, epoch = Coop.tale.epoch,
		foes = Coop.foes.roll(), fights = fights, checkpoint = Game.checkpoint_id}

func compare(name_: String) -> void:
	await wait(0.8 + Coop.link.round_trip)
	var mine := {}
	var theirs := {}
	var odd: Array = []
	# Something may be on its way at the very moment of looking. It has two more chances to arrive.
	for turn in 3:
		mine = digest()
		theirs = await swap("%s%d" % [name_, turn], mine)
		# In a fight that goes on, another one is on its way each time. Only one that stays unknown to either is wrong.
		var only: Array = (mine.foes.keys() + theirs.get("foes", {}).keys()).filter(func(id: int) -> bool: return not (mine.foes.has(id) and theirs.get("foes", {}).has(id)))
		odd = only if turn == 0 else only.filter(func(id: int) -> bool: return odd.has(id))
		if only:
			note("%s: only one of the two has %s; so all along %s" % [name_, only, odd])
		if theirs.has("foes") and odd.is_empty():
			for id: int in only:
				mine.foes.erase(id)
				theirs.foes.erase(id)
		mine.erase("checkpoint")
		theirs.erase("checkpoint")
		if _alike(mine, theirs) or theirs.is_empty():
			break
		await wait(0.7 + Coop.link.round_trip)
	for k: String in mine:
		check(_alike(mine[k], theirs.get(k)), "both agree on %s%s" % [k, "" if _alike(mine[k], theirs.get(k)) else ": %s here, %s there" % [mine[k], theirs.get(k)]])

## What is moving is looked at a moment apart, so lengths and angles may differ by a little.
func _alike(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return absf(a - b) < 0.15
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _alike(a[i], b[i]))
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k: Variant) -> bool: return b.has(k) and _alike(a[k], b[k]))
	return typeof(a) == typeof(b) and a == b

func settled() -> bool:
	return await until(settled_now, 40.0)

func close_menus() -> void:
	if level and level.hud and level.hud._open:
		level.hud._open.queue_free()
		await get_tree().process_frame

# ---- the acts ----------------------------------------------------------

func join() -> void:
	if host:
		check(Coop.open_game(side.port) == "", "the host opens a game")
		await meet("open")
	else:
		await meet("open")
		check(CoopLan.parse("999.1.1.1", 1).is_empty(), "a bad address is refused")
		check(Coop.join("8.8.8.8").contains("home network"), "an address outside the home is refused")
		check(Coop.join("127.0.0.1:%d" % side.port) == "", "the guest asks to join")
		check(await until(func() -> bool: return Coop.active, 12.0), "the guest is let in")
	if host:
		check(await until(func() -> bool: return Coop.link.other != 0, 15.0), "the host sees somebody join")
		Game.new_game(Tuning.STANDARD)
	check(await settled(), "both are in the level")
	check(Coop.players().size() == 2, "there are two players")
	check(Coop.guest != host and Coop.host == host, "each knows which it is")
	check(Coop.name_of(me) == ("Marlow" if host else "Moss") and Coop.name_of(partner) == ("Moss" if host else "Marlow"), "each has the right name")
	check(level.get_node_or_null("ForTwo") != null and level.get_node_or_null("ForOne") == null, "the level is laid out for two")
	check(not partner.visible or me.global_position.distance_to(partner.global_position) > 0.5, "nobody is drawn inside the other")
	await wait(0.6)
	# On a bad line what lets the other begin may have to be sent several times. Until then nobody is shown.
	check(await until(func() -> bool: return partner.visible and me.global_position.distance_to(partner.global_position) > 0.8, 12.0), "they stand side by side")
	if host:
		for id: StringName in [&"spanner", &"rivet_gun", &"breacher"]:
			Game.loadout.give_weapon(id)
			Game.loadout.loaded[id] = 12
		Game.loadout.reserve = {rivets = 40, shells = 12}
	check(await until(func() -> bool: return Game.loadout.has_weapon(&"rivet_gun") and Game.loadout.has_weapon(&"breacher")), "weapons are shared")
	Game.loadout.reserve[&"rivets"] = 40
	me.arsenal.select(&"rivet_gun")
	check(await until(func() -> bool: return partner.weapon == &"rivet_gun"), "each sees what the other holds")
	note("round trip %d ms" % roundi(Coop.link.round_trip * 1000.0))
	check(Coop.signs.teach > 0.0, "each is told how to point")
	var clocks := await swap("clocks", {now = Coop.clock(), real = Time.get_unix_time_from_system()})
	var apart := absf((clocks.now - clocks.real) - (Coop.clock() - Time.get_unix_time_from_system()))
	check(apart < 0.1, "the shared clock has not been put wrong by the loading (%.0f ms apart)" % (apart * 1000.0))
	var warning := CoopScreen.exit_warning()
	check(warning.contains("Moss will be disconnected") if host else warning.contains("Marlow keeps the save"), "and what leaving would mean")
	await compare("start")

func move() -> void:
	await meet("go")
	# One walks while the other watches how evenly it looks.
	for turn in 2:
		await meet("turn%d" % turn)
		if host == (turn == 0):
			await hold(KEY_W, 1.6)
			await wait(1.0)
		else:
			var from := partner.global_position
			var last := from
			var steps: Array[float] = []
			var then := Time.get_ticks_usec()
			var before := then
			var end := Time.get_ticks_msec() + 2600
			while Time.get_ticks_msec() < end:
				await get_tree().physics_frame
				# As if every tick took as long as it should: this machine is a busy one.
				# What is seen now was worked out in the last tick, so it is that one's length that counts.
				steps.append(partner.global_position.distance_to(last) / maxf((then - before) * 0.00006, 1.0))
				before = then
				then = Time.get_ticks_usec()
				last = partner.global_position
			check(last.distance_to(from) > 3.0, "the walk is seen here (%.1f m)" % last.distance_to(from))
			var moving := steps.filter(func(s: float) -> bool: return s > 0.02)
			moving.sort()
			var usual: float = moving[moving.size() / 2] if moving else 0.0
			check(steps.max() < usual * 2.5, "without jumps: %.3f m a tick, %.3f at most" % [usual, steps.max()])
			var held := 0
			for i in range(1, steps.size() - 1):
				held += int(steps[i] < usual * 0.2 and steps[i - 1] > usual * 0.5 and steps[i + 1] > usual * 0.5)
			check(held <= 2, "without stops (%d)" % held)
	await meet("rest")
	await wait(0.5 + Coop.link.round_trip)
	var theirs := await swap("spots", {at = me.global_position, yaw = me.view.yaw})
	var off := partner.global_position.distance_to(theirs.at)
	check(off < 0.08, "at rest each is where the other says (%.3f m off)" % off)
	key(KEY_CTRL, true)
	await wait(0.7 + Coop.link.round_trip)
	await meet("low")
	check(partner.motor.crouched == me.motor.crouched, "crouching shows")
	await meet("up")
	key(KEY_CTRL, false)
	await wait(0.4)
	# Pointing and gestures.
	if not host:
		Coop.signs.point(me, Vector3(1, 2, 3))
		Coop.signs.gesture(me, &"now")
	check(await until(func() -> bool: return Coop.signs.marks.any(func(m: Dictionary) -> bool: return m.number == 1)), "a marker both can see")
	check(await until(func() -> bool: return Coop.signs.counting() > 0.0), "a count both can hear")
	var count := await swap("count", {at = Coop.signs.count_to, now = Coop.clock(), real = Time.get_unix_time_from_system()})
	check(absf(count.at - Coop.signs.count_to) < 0.001, "the count ends at one moment on the shared clock")
	var apart := absf((count.now - count.real) - (Coop.clock() - Time.get_unix_time_from_system()))
	check(apart < 0.03, "the shared clocks agree (%.1f ms apart)" % (apart * 1000.0))
	# One looks at another window, or their pad runs flat.
	for turn in 2:
		await meet("away%d" % turn)
		if host == (turn == 0):
			level.hud._stop_for_player()
		await wait(0.5 + Coop.link.round_trip)
		if host == (turn == 0):
			check(level.hud._open is PauseMenu and me.in_menu, "nobody at the controls: the menu opens here")
		else:
			check(level.hud._open == null and me.controlled, "and not for the other")
			var from := me.global_position
			await hold(KEY_S, 0.3)
			check(me.global_position.distance_to(from) > 0.4, "who can go on")
		check(not get_tree().paused, "the world does not stop")
		await meet("back%d" % turn)
		if host == (turn == 0):
			(level.hud._open as Screen).close()
			check(await until(func() -> bool: return level.hud._open == null and me.controlled, 2.0), "and play goes on when they are back")
	await _harder()

## The host chooses another difficulty, and the guest, who cannot, sees it in the menu that is open there.
func _harder() -> void:
	level.hud._stop_for_player()
	var menu := level.hud._open as PauseMenu
	var tail := "" if host else " (host only)"
	check(menu._difficulty.text == "Difficulty: Standard" + tail and menu._difficulty.disabled != host, "the menu says '%s'" % menu._difficulty.text)
	await meet("menus")
	if host:
		check(Game.choose_difficulty(Tuning.NIGHTMARE), "the save is written")
	check(await until(func() -> bool: return menu._difficulty.text == "Difficulty: Nightmare" + tail, 3.0), "then '%s'" % menu._difficulty.text)
	check(Game.difficulty == Tuning.NIGHTMARE and (host or not Coop.tale._copy or int(Coop.tale._copy.difficulty) == Tuning.NIGHTMARE), "it counts for both")
	await meet("harder")
	if host:
		Game.choose_difficulty(Tuning.STANDARD)
	check(await until(func() -> bool: return Game.difficulty == Tuning.STANDARD, 3.0), "and back")
	menu.close()
	await until(func() -> bool: return level.hud._open == null and me.controlled, 2.0)

## A deck with a ladder, on both machines, and both players on it at once.
func ladder() -> void:
	var deck := StaticBody3D.new()
	deck.collision_layer = Layers.WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 3, 4)
	var shape := CollisionShape3D.new()
	shape.shape = box
	deck.add_child(shape)
	deck.position = Vector3(-10.75, 1.5, 15)
	level.add_child(deck)
	var rungs := Ladder.new()
	rungs.name = "Rungs"
	rungs.size.y = 3.5
	rungs.position = Vector3(-9.4, 0, 15)
	rungs.rotation.y = PI / 2.0
	level.add_child(rungs)
	await wait(0.1)
	await climbs(rungs)
	await walk(Vector3(-0.8 if host else 0.8, 0, 15))
	await meet("over")
	rungs.queue_free()
	deck.queue_free()

## Up one behind the other and off beside each other, then down again the other way about. Each looks at how the other does it.
func climbs(on: Ladder) -> void:
	var top := on.floors()[0].y if on.floors() else on.size.y - 0.5
	var foot := on.line(0.3) + on.global_basis.z * 0.45
	for up: bool in [true, false]:
		var way := "up" if up else "down"
		var first := host == up
		await meet("%s_%s" % [on.name, way])
		var seen := {low = INF, high = -INF, held = 0, bare = 0}
		var watch := func() -> void:
			if partner.motor.mode == PlayerMotor.Mode.LADDER and is_instance_valid(partner.diver):
				var y := on.to_local(partner.global_position).y
				seen.low = minf(seen.low, y)
				seen.high = maxf(seen.high, y)
				seen[&"held" if partner.diver._ladder == on else &"bare"] += 1
		get_tree().physics_frame.connect(watch)
		if not first:
			await until(func() -> bool:
				var y := on.to_local(partner.global_position).y
				return partner.motor.mode == PlayerMotor.Mode.LADDER and (y > minf(1.4, top - 1.2) if up else y < top - 1.6), 8.0)
		if up:
			me.place(Transform3D(Basis(Vector3.UP, on.facing()), foot))
			await wait(0.3)
		check(await _climb(on, up, top), "%s: %s and off, at %s" % [on.name, way, on.to_local(me.global_position)])
		var theirs := await swap("%s_%s" % [on.name, way], {at = me.global_position})
		await wait(0.4 + Coop.link.round_trip)
		get_tree().physics_frame.disconnect(watch)
		check(seen.held > 4 * seen.bare + 10 and seen.high - seen.low > (top - 1.3) * 0.7, "%s: the other is seen to climb %s by the rungs: %s" % [on.name, way, seen])
		var off := partner.global_position.distance_to(theirs.get("at", Vector3.INF))
		check(partner.motor.mode == PlayerMotor.Mode.WALK and off < 0.3, "%s: and to get off, %.2f m from where they say" % [on.name, off])
		if up:
			var apart := me.global_position.distance_to(partner.global_position)
			check(apart > 0.4, "%s: there is room for both at the top, %.2f m apart, here %s" % [on.name, apart, on.to_local(me.global_position)])

func _climb(on: Ladder, up: bool, top: float) -> bool:
	face(on.line(1.5 if up else top - 0.6))
	if not on.can_use(me):
		# Set down further off, beside the other: a step closer.
		key(KEY_W, true)
		await until(func() -> bool: return on.can_use(me), 2.0)
		key(KEY_W, false)
	await press(on)
	if not await until(func() -> bool: return me.motor.mode == PlayerMotor.Mode.LADDER, 1.0):
		return false
	var code := KEY_W if up else KEY_S
	key(code, true)
	var off := await until(func() -> bool: return me.motor.mode != PlayerMotor.Mode.LADDER, 4.0 + top)
	key(code, false)
	await wait(0.3)
	var y := on.to_local(me.global_position).y
	return off and me.motor.mode == PlayerMotor.Mode.WALK and me.is_on_floor() and (absf(y - top) < 0.3 if up else y < 0.7)

## Keeps the one behind the door from coming out before its act, and the checkpoint on the way there from being brushed
## before there is anything to remember.
func hold_resident(on: bool) -> void:
	level.get_node("Checkpoint").set_physics_process(not on)
	if host:
		var who: Enemy = level.get_node("Fight/Resident")
		if on and who.process_mode != Node.PROCESS_MODE_DISABLED:
			who.process_mode = Node.PROCESS_MODE_DISABLED
			who.senses.close()
		elif not on and who.process_mode == Node.PROCESS_MODE_DISABLED:
			who.process_mode = Node.PROCESS_MODE_INHERIT
			who.senses.setup(who)

func doors() -> void:
	hold_resident(true)
	var switch: Switch = level.get_node("PowerSwitch")
	var door: Door = level.get_node("Door")
	await meet("go")
	if not host:
		await walk(Vector3(-3, 0, 5.6))
		await press(switch)
	check(await until(func() -> bool: return switch.is_on), "the guest throws the switch, and both see it thrown")
	check(await until(func() -> bool: return bool(Game.flag(&"example_power"))), "its flag is set for both")
	check(await until(func() -> bool: return Game.objective == "Get through the door"), "both have the new objective")
	await meet("power")
	if host:
		await walk(Vector3(0, 0, 5.4))
		await press(door._handles[1])
	check(await until(func() -> bool: return door.is_open), "the host opens the door for both")
	await meet("opened")
	if not host:
		await walk(Vector3(0.6, 0, 5.6))
		await press(door._handles[1])
	check(await until(func() -> bool: return not door.is_open), "the guest shuts it for both")
	await wait(0.8)
	check(door._panel.transform.origin.length() < 0.01, "it is really shut")
	await meet("shut")
	if host:
		await press(door._handles[1])
	await until(func() -> bool: return door.is_open)
	await compare("doors")

func things() -> void:
	hold_resident(true)
	await meet("go")
	# A pickup that the level put there is enough for both.
	var rivets := Game.loadout.reserve.get(&"rivets", 0) as int
	if not host:
		await walk(Vector3(2, 0, 14), 0.3)
	check(await until(func() -> bool: return level.get_node_or_null("Rivets") == null), "the guest takes the rivets, and they are gone for both")
	check(await until(func() -> bool: return Game.loadout.reserve.get(&"rivets", 0) > rivets), "both have more")
	await meet("taken")
	# A crate.
	var crate := level.get_node("Crate") as Node3D
	if not host:
		await walk(Vector3(-8.6, 0, 11))
		me.arsenal.select(&"rivet_gun")
		await wait(0.6)
		for i in 6:
			if is_instance_valid(crate) and not crate.is_queued_for_deletion():
				face(crate.global_position)
				await get_tree().process_frame
				click(true)
				await wait(0.1)
				click(false)
				await wait(0.25 + Coop.link.round_trip)
	check(await until(func() -> bool: return level.get_node_or_null("Crate") == null), "the guest shoots a crate to pieces for both")
	await meet("crate")
	# The example valve.
	var valve: SharedValve = level.get_node("Valve")
	if host:
		await walk(Vector3(3, 0, 5.8))
		await press(valve)
	else:
		await walk(Vector3(2.6, 0, 6.2))
		await until(func() -> bool: return valve.quarters == 1)
		await press(valve)
	check(await until(func() -> bool: return valve.quarters == 2), "each turns the example valve a quarter")
	await meet("half")
	if not host:
		valve.kick()
	check(await until(func() -> bool: return valve.quarters == 3), "Coop.ask() reaches the host, and the answer comes back")
	await meet("asked")
	if host:
		valve.reset()
	check(await until(func() -> bool: return valve.quarters == 0), "a thing can go back to its start")
	await meet("reset")
	await _told_by_the_host(valve)
	# Something a script swings about.
	var swinger := level.get_node("Swinger") as Node3D
	if host:
		for i in 40:
			swinger.position.x = 10.0 + sin(i * 0.1)
			await get_tree().physics_frame
		swinger.position.x = 8.0
	check(await until(func() -> bool: return absf(swinger.position.x - 8.0) < 0.01), "coop_moving things move for both")
	# Riding the lift together.
	var lift: ElevatorPlatform = level.get_node("Lift")
	await walk(Vector3(6.5 if host else 7.5, 0, 9), 0.25)
	await meet("aboard")
	if host:
		lift.go()
	var worst := 0.0
	await until(func() -> bool: return lift.global_position.y > 0.5, 4.0)
	var end := Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		worst = maxf(worst, absf(partner.global_position.y - lift.global_position.y - 0.1))
	check(worst < 0.12, "the partner's feet stay on the lift (%.3f m off at worst)" % worst)
	check(await until(func() -> bool: return lift.at_end and not lift.moving and lift.global_position.y > 3.05), "the lift arrives for both")
	check(me.global_position.y > 3.0, "and has carried this player up")
	await meet("up")
	if host:
		lift.go()
	await until(func() -> bool: return not lift.at_end and lift.global_position.y < 0.15)
	await compare("things")

## What nobody touches and the host alone knows of: a thing that is switched off, a word to whoever waits, loot, and what is thrown.
func _told_by_the_host(valve: Interactable) -> void:
	for on: bool in [false, true]:
		if host:
			valve.enabled = on
		check(await until(func() -> bool: return valve.enabled == on and valve.can_use(me) == on), "what a level switches %s is so for both" % ("on" if on else "off"))
		await meet("switched%s" % on)
	var said: Array[String] = []
	var hear := func(text: String, _icon: StringName) -> void: said.append(text)
	Game.toast.connect(hear)
	await meet("listening")
	if host:
		Coop.tale.ask_to_wait(partner)
		await wait(0.5)
		check(said.is_empty(), "nobody else is told to wait: %s" % [said])
	else:
		check(await until(func() -> bool: return "Wait for Marlow" in said), "the guest is told whom to wait for")
	Game.toast.disconnect(hear)
	# What fell from an enemy lies there for both, and is for whoever takes it. The crate left something too, further off
	var spot := Vector3(-2, 0, 10)
	var lies := func() -> Array: return level.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
		return n is Pickup and n.dropped and n.global_position.distance_to(spot) < 1.5 and not n.is_queued_for_deletion())
	Game.loadout.reserve[&"rivets"] = 10
	await wait(0.6 + Coop.link.round_trip)
	await meet("before_loot")
	if host:
		Pickup.drop(level, spot + Vector3.UP * 0.6, &"rivets", 9)
	check(await until(func() -> bool: return lies.call().size() == 1), "loot lies there for both")
	await meet("loot")
	if not host:
		await walk(spot, 0.3)
	check(await until(func() -> bool: return lies.call().is_empty()), "the guest takes it, and it is gone for both")
	await wait(0.4 + Coop.link.round_trip)
	check((Game.loadout.reserve[&"rivets"] > 10) != host, "only the guest has more: %d" % Game.loadout.reserve[&"rivets"])
	# Far from both
	var at := Vector3(-9, 0, 17)
	var of := func(what: Script) -> Array: return level.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
		return is_instance_of(n, what) and not n.is_queued_for_deletion())
	await meet("throw")
	if host:
		Spit.lob(Vector3(-9, 3, 9), at, level.get_node("Fight/Resident"), 5.0)
	check(await until(func() -> bool: return of.call(Spit).size() == 1), "what an enemy throws is seen by both")
	check(await until(func() -> bool: return of.call(AcidPool).any(func(p: Node3D) -> bool: return p.global_position.distance_to(at) < 1.5)), "and so is the acid where it lands")
	check(await until(func() -> bool: return of.call(Spit).is_empty()), "and nothing goes on flying")
	await meet("landed")

const CLUE := &"d1_tunnel_two"

func _clue_kept(when: String) -> void:
	# The level may have given one of its own.
	var all := Clues.by_place().filter(func(e: Dictionary) -> bool: return e.title == "Service tunnel")
	check(all.size() == 1 and all[0].text == "“The shutters need power. The Line carries it. So does water.”",
		"%s, what Tully said is in this one's journal, once: %s" % [when, all])

## Tully's clue reaches both journals; each hears it again alone, and it stays one clue.
func clues() -> void:
	await meet("go")
	check(String(CLUE) not in Clues.so_far(), "nothing is given away beforehand: %s" % [Clues.so_far()])
	if host:
		Story._zone_clock = Story.QUIET
		Story.direct(CLUE)
	check(await until(func() -> bool: return Clues.last() == String(CLUE), 30.0), "Tully gives both a clue")
	# Once he has finished
	await until(func() -> bool: return level.hud._again.modulate.a > 0.9, 20.0)
	check(level.hud._again.modulate.a > 0.9, "each is shown the button for hearing it again")
	check(await until(func() -> bool: return not Story._speaking and Story._captions._back.modulate.a < 0.05, 15.0), "the subtitles go")
	_clue_kept("afterwards")
	for one: String in ["guest", "host"]:
		await meet(one + "_asks")
		var lines := [0]
		var count := func(_id: StringName) -> void: lines[0] += 1
		Story.line_started.connect(count)
		if side.who == one:
			key(KEY_T, true)
			await wait(0.1)
			key(KEY_T, false)
			check(Story._speaking and Story._captions._text.text.begins_with("The shutters need power"), "one press says it again")
		var heard := await until(func() -> bool: return Story._speaking, 1.2)
		check(heard == (side.who == one), "to the %s alone" % one)
		check(lines[0] == 0, "and as nothing new")
		Story.line_started.disconnect(count)
		await meet(one + "_heard")
		await until(func() -> bool: return not Story._speaking, 10.0)
	if host:
		Story._say(CLUE, Story.find_line(CLUE))
	check(await until(func() -> bool: return Story._speaking, 5.0), "he says it a second time")
	await until(func() -> bool: return not Story._speaking, 10.0)
	_clue_kept("said twice")
	await compare("clues")

## A warden after the truce is in neither one's way, on either machine; before it and after it, it is.
func friend() -> void:
	me.invulnerable = true
	var spot := Vector3(4, 0.05, 13)
	var here := Vector3(4, 0.05, 17)
	var mine := func() -> Warden:
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e is Warden and e.alive:
				return e
		return null
	me.place(Transform3D(Basis(), Vector3(0 if host else 4, 0.05, 17)))
	await wait(0.5)
	if host:
		var made: Warden = (load("res://enemies/warden.tscn") as PackedScene).instantiate()
		level.add_child(made)
		made.global_position = spot
		made.set_physics_process(false)
	check(await until(func() -> bool: return mine.call() != null), "both see the warden")
	var w: Warden = mine.call()
	for friendly: bool in [false, true, false]:
		if host:
			Game.set_flag(&"warden_truce", friendly)
		check(await until(func() -> bool: return bool(Game.flag(&"warden_truce")) == friendly), "both know whether there is a truce")
		check(await until(func() -> bool: return w.collision_layer == (Layers.SLEEPER if friendly else Layers.ENEMY)), "and so does the warden's body")
		for turn in 2:
			await meet("walk%s%d" % [friendly, turn])
			if host == (turn == 0):
				me.place(Transform3D(Basis(), here))
				await wait(0.3)
				await hold(KEY_W, 1.8)
				var past := me.global_position.z < spot.z - 1.0
				check(past == friendly, "straight at it one gets to z %.1f, truce %s" % [me.global_position.z, friendly])
				me.place(Transform3D(Basis(), Vector3(0, 0.05, 17)))
				await wait(0.3)
			await meet("walked%s%d" % [friendly, turn])
		if friendly:
			# Left to itself it steps back from whoever stands in it, and comes along
			for turn in 2:
				await meet("near%d" % turn)
				me.place(Transform3D(Basis(), spot + Vector3(0, 0, 0.5) if host == (turn == 0) else Vector3(0, 0.05, 16)))
				await wait(0.3 + Coop.link.round_trip)
				await meet("stand%d" % turn)
				if host:
					w.global_position = spot
					w.set_physics_process(true)
					w._to(Enemy.State.IDLE)
				await wait(2.5)
				if host == (turn == 0):
					var gap := w.flat_distance(me.global_position)
					check(gap > 1.4 and gap < 7.0, "it steps back from the one it stands in (%.1f m)" % gap)
				await meet("stood%d" % turn)
			# It walks with whoever is nearest: both stand in one place
			me.place(Transform3D(Basis(), Vector3(-4 if host else -5.5, 0.05, 17)))
			await wait(0.3 + Coop.link.round_trip)
			await meet("both aside")
			if host:
				w.global_position = Vector3(9, 0.05, 10)
				w._to(Enemy.State.IDLE)
				await until(func() -> bool: return w.flat_distance(me.global_position) < 6.5, 10.0)
				check(w.flat_distance(me.global_position) < 6.5, "it still comes along (%.1f m)" % w.flat_distance(me.global_position))
				w.set_physics_process(false)
				w.velocity = Vector3.ZERO
				w.global_position = spot
			await meet("together")
			await wait(0.6 + Coop.link.round_trip)
	if host:
		w.queue_free()
	await compare("friend")

func click(on: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = on
	Input.parse_input_event(event)

func fight() -> void:
	var zone: EncounterZone = level.get_node("Fight")
	# Neither is meant to fall yet.
	me.invulnerable = true
	hold_resident(false)
	var door: Door = level.get_node("Door")
	await meet("go")
	Game.loadout.loaded[&"rivet_gun"] = 12
	Game.loadout.reserve[&"rivets"] = 60
	Game.loadout.reserve[&"shells"] = 16
	Game.loadout.injectors = 3
	var bodies := {}
	var hits := [0, 0]
	me.hit_landed.connect(func(_h: Hit, killed: bool) -> void:
		hits[0] += 1
		hits[1] += int(killed))
	await walk(Vector3(-0.4 if host else 0.5, 0, 6.5), 0.4)
	await walk(Vector3(-0.4 if host else 0.5, 0, 2.0), 0.4)
	await meet("inside")
	await walk(Vector3(-2 if host else 2, 0, -0.5), 0.5)
	check(await until(func() -> bool: return zone.running), "the fight has started for both")
	check(await until(func() -> bool: return door.sealed and not door.is_open), "the door is sealed for both")
	var bot := Bot.new()
	bot.setup(me, &"competent", 5 if host else 9)
	add_child(bot)
	bot.goal = Vector3(-1.5 if host else 1.5, 0, -6)
	var worst := 0.0
	var whose := ""
	var leaps := 0
	var from := Time.get_ticks_msec()
	while not zone.done and Time.get_ticks_msec() - from < 80000:
		await get_tree().physics_frame
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			bodies[e.get_instance_id()] = true
			if not host and e.alive and Coop.foes._tracks.has(Coop.foes.id_of(e)):
				leaps += int(Coop.foes._tracks[Coop.foes.id_of(e)].jumped)
				if e.velocity.length() > worst:
					worst = e.velocity.length()
					var track: CoopTrack = Coop.foes._tracks[Coop.foes.id_of(e)]
					whose = "%s at %s, %s, shown for %.3f, slip %s, of %s" % [e.id, e.global_position, e.velocity, track._asked, track._slip,
						track.marks.slice(0, 4).map(func(m: CoopTrack.Mark) -> String: return "%.3f %s" % [m.time, m.at.snapped(Vector3.ONE * 0.01)])]
	bot.queue_free()
	if not check(zone.done, "the fight ends for both") and host:
		note("left over: %s, %d to come" % [zone._alive.map(func(e: Enemy) -> String: return "%s at %s, state %d, alive %s" % [e.id, e.global_position, e.state, e.alive]), zone._pending])
	check(await until(func() -> bool: return not door.sealed), "the door is free again")
	note("%d hits, %d kills by this one; %d bodies seen, %d leaps shown as such, fastest %.1f m/s" % [hits[0], hits[1], bodies.size(), leaps, worst])
	if not host:
		check(hits[0] > 0, "the guest's shots land")
		check(worst < 35.0, "no enemy jumps about (%.1f m/s at most, %s)" % [worst, whose])
	var theirs := await swap("count", {bodies = bodies.size()})
	# Four and a resident for one; a dead host may let a skitter out.
	check(bodies.size() >= 7, "there were more of them than for one (%d, against 5)" % bodies.size())
	check(theirs.bodies == bodies.size(), "both met the same number")
	check(await until(func() -> bool: return Game.objective == "Leave"), "both are told what is next")
	me.invulnerable = false
	await wait(1.5)
	await compare("after")

func down() -> void:
	for turn in 2:
		await meet("go%d" % turn)
		var falls := host == (turn == 1)
		me.health = 100.0
		if falls:
			await walk(Vector3(1.0, 0, -2), 0.3)
		else:
			await walk(Vector3(-1.0, 0, -2), 0.3)
		await meet("close%d" % turn)
		if turn == 0 and host:
			# The host's world hurts the guest.
			partner.take_hit(Hit.make(60.0, &"melee", null, partner.aim_point(), Vector3.BACK))
			partner.take_hit(Hit.make(80.0, &"melee", null, partner.aim_point(), Vector3.BACK))
		elif turn == 1 and host:
			me.take_hit(Hit.make(60.0, &"melee", null, me.aim_point(), Vector3.BACK))
			me.take_hit(Hit.make(80.0, &"melee", null, me.aim_point(), Vector3.BACK))
		if falls:
			check(await until(func() -> bool: return me.down), "this player falls instead of dying")
			check(not me.targetable(), "and is left alone")
		else:
			check(await until(func() -> bool: return partner.down), "the partner is seen to fall")
		await meet("fallen%d" % turn)
		if falls:
			check(await until(func() -> bool: return not me.down and me.alive and me.controlled, 9.0), "and is helped up")
			check(me.health >= 30.0 and me.health <= 40.0, "with some health (%d)" % me.health)
		else:
			await press(partner.get_node("Help"))
			check(await until(func() -> bool: return not partner.down), "holding the button helps them up")
	await compare("up")

func both_down() -> void:
	await meet("go")
	var was: int = Coop.tale.epoch
	if host:
		check(Game.checkpoint_id == "Checkpoint", "the checkpoint on the way was reached")
	# Whoever was helped up in the act before cannot be hurt for a moment.
	await until(func() -> bool: return me._shield <= 0.0)
	me.health = 20.0
	Game.loadout.health = me.health
	check(await until(func() -> bool: return partner.health == 20.0), "each sees that the other is hurt")
	await meet("hurt")
	if host:
		# Saved with little health, by a checkpoint that heals and by one that does not
		var mark: Checkpoint = level.get_node("Checkpoint")
		var heals := mark.restore_health
		var before := SaveFile.read()
		for to: float in [0.0, 30.0]:
			mark.restore_health = to
			mark.activate()
			var saved := SaveFile.read()
			check(saved.loadout.health == maxf(20.0, to) and saved.level_states.coop.health == maxf(20.0, to),
				"a checkpoint that heals to %d saves the health of both (%.0f and %.0f)" % [to, saved.loadout.health, saved.level_states.coop.health])
		mark.restore_health = heals
		# Back to what was saved on the way, but both of them low
		before.loadout.health = 20.0
		before.level_states.coop.health = 20.0
		SaveFile.write(before)
	await meet("ready")
	Coop.people.hurting = true
	me.take_hit(Hit.make(60.0, &"melee", null, me.aim_point(), Vector3.BACK))
	me.take_hit(Hit.make(80.0, &"melee", null, me.aim_point(), Vector3.BACK))
	Coop.people.hurting = false
	check(me.down, "this one is down")
	check(await until(func() -> bool: return Coop.tale.epoch == was + 1, 12.0), "with both down the level goes back")
	check(await settled(), "both are in it again")
	check(me.alive and not me.down, "on their feet")
	check(me.health == Game.retry_floor().health, "with enough health to go on (%.0f)" % me.health)
	check(me.global_position.distance_to(Vector3(0, 0, 6)) < 3.0, "at the checkpoint (%s)" % me.global_position.snapped(Vector3.ONE * 0.1))
	check(level.get_node("PowerSwitch").is_on, "what was done before it is still done")
	check(not level.get_node("Fight").done, "what came after is not")
	if "things" in side.plan:
		check(level.get_node_or_null("Crate") == null, "broken things stay broken")
	await compare("back")

func next() -> void:
	await meet("go")
	var was: int = Coop.tale.epoch
	if host:
		level.finish()
	check(await until(func() -> bool: return level.hud._open is Summary), "both see the summary")
	await meet("read")
	if not host:
		check(not Coop.may_move_on(), "the guest says it is ready")
		await wait(0.5 + Coop.link.round_trip)
	await meet("guest_done")
	if host:
		check(Coop.tale.epoch == was, "nobody is dragged on")
		Coop.may_move_on()
	check(await until(func() -> bool: return Coop.tale.epoch == was + 1, 15.0), "both go on together")
	check(await settled(), "both are in the next level")
	check(Game.level_id == &"l2_workings", "it is the next one")
	check(Game.loadout.has_weapon(&"rivet_gun"), "with what they carried")
	check(me.global_position.distance_to(Vector3(0, 0, 17)) < 3.0, "at its start")
	await compare("next")
	# A scene for both.
	await meet("scene")
	if host:
		Story.cutscene(&"cs_power")
	check(await until(func() -> bool: return Story.in_cutscene), "a scene plays for both")
	await wait(0.4)
	check(Coop.skip_hint().begins_with("Both players"), "both are told that it takes two to skip")
	# Else the host already waits before the guest has looked
	await meet("hinted")
	if host:
		key(KEY_E, true)
		await wait(1.5)
		check(Story.in_cutscene, "one alone cannot skip it")
		check(Coop.skip_hint().begins_with("Waiting for Moss"), "and is told who is waited for")
	else:
		check(await until(func() -> bool: return Coop.partner_skips(), 6.0), "the other is told that somebody waits")
		check(Coop.skip_hint().begins_with("Marlow is waiting"), "and who it is")
	await meet("alone")
	if not host:
		key(KEY_E, true)
	check(await until(func() -> bool: return not Story.in_cutscene, 6.0), "both together can")
	key(KEY_E, false)
	check(await until(func() -> bool: return bool(Game.flag(&"example_seen"))), "and it leaves its mark for both")
	check(await until(func() -> bool: return me.controlled), "both can move again")
	await compare("scene")

## The last chapter there is for two: a card that says so, back to where a game is chosen, and on from there once there is more.
func rest() -> void:
	var last: StringName = Coop.chapters()[-1].id
	if not Coop.more_to_come():
		return
	var after: StringName = Game.LEVELS[Game.level_index(last) + 1].id
	if Game.level_id != last and host:
		Game.start_level(last)
	check(await until(func() -> bool: return Game.level_id == last and settled_now(), 30.0), "both are in the last chapter for two")
	await meet("go")
	if host:
		Game.loadout.give_ammo(&"rivets", 7)
		level.finish()
	check(await until(func() -> bool: return level.hud._open is Summary), "both see the summary")
	await meet("read")
	var was: int = Coop.tale.epoch
	(level.hud._open as Summary)._go_on()
	check(await until(func() -> bool: return level.hud._open is CoopRestScreen), "both are told that there is no more yet")
	check(Coop.tale.epoch == was and Game.level_id == last, "nobody is taken anywhere")
	var had: Dictionary = Game.loadout.to_dict()
	if host:
		var save := SaveFile.read()
		check(save.waiting and save.level == last and save.level_starts.has(Game.CARRIED), "the save waits for the next chapter")
	await meet("told")
	if host:
		Coop.tale.go_home()
	check(await until(func() -> bool: return Game.level == null and not Game.is_busy(), 12.0), "both have left the level")
	var page: Screen = get_tree().current_scene._child
	check(page is CoopLobbyScreen if host else page is CoopJoinScreen, "and are where a game is chosen: %s" % page)
	check(Coop.active and Coop.link.other != 0, "still joined")
	if host:
		var says := page.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
		check(not says.any(func(t: String) -> bool: return t.begins_with("Continue")) and "Chapters" in says, "there is nothing to continue: %s" % [says])
	else:
		check(page.get(&"_status").text.begins_with("You are in"), "Moss is told to wait")
	await meet("home")
	# Another chapter has opened by the time they play again.
	Coop.trying = [last, after] as Array[StringName]
	if host:
		Game.open_what_waited()
		var save := SaveFile.read()
		check(not save.waiting and save.level == after and String(after) in save.reached, "the save now stands at the new chapter")
		Game.continue_game()
	check(await until(func() -> bool: return Game.level_id == after and settled_now(), 30.0), "both go on into it")
	var has := Game.loadout.to_dict()
	check(str(has.reserve) == str(had.reserve) and str(has.weapons) == str(had.weapons), "with what they carried: %s and %s; before, %s and %s" % [has.reserve, has.weapons, had.reserve, had.weapons])
	await compare("on")

## A scene that a level's script begins on a flag, as most are: once for both, on a good line and when the host's certain words hang and
## only the quick ones come. Then it ends for the guest before those are back, and what waited for its end goes on then, not before.
func hang() -> void:
	var out: String = side.folder.path_join("words_out")
	var seen := {begun = 0, over = 0, went_on = 0, early = false}
	Story.cutscene_started.connect(func(_id: StringName) -> void: seen.begun += 1)
	Story.cutscene_finished.connect(func(_id: StringName) -> void: seen.over += 1)
	Story.script_data.get_or_add("cutscenes", {})["cs_hang"] = [{wait = 40.0, text = "."}]
	Game.flag_changed.connect(func(flag: StringName, _value: Variant) -> void:
		if not flag.begins_with("hang_"):
			return
		await Story.cutscene(&"cs_hang")
		seen.early = seen.early or Story.in_cutscene
		seen.went_on += 1)
	# The third is a second showing long after the first, and nothing hangs: its script may not take the first one's end for its own
	for way: String in ["well", "stuck", "again"]:
		var from := {begun = seen.begun, over = seen.over, went_on = seen.went_on}
		await meet(way)
		if host and way == "stuck":
			FileAccess.open(out, FileAccess.WRITE).store_string("x")
			await wait(0.3)
		if host:
			Game.set_flag(StringName("hang_" + way))
		check(await until(func() -> bool: return Story.in_cutscene, 2.5), "%s: the scene begins for both" % way)
		await meet(way + "_seen")
		await wait(2.0)
		check(Story.in_cutscene and seen.begun == from.begun + 1 and seen.over == from.over, "%s: once, and runs on" % way)
		await meet(way + "_on")
		if host:
			Story.end_cutscene()
		check(await until(func() -> bool: return not Story.in_cutscene and me.controlled, 2.5), "%s: it ends for both, line or no line" % way)
		await meet(way + "_over")
		if host and way == "stuck":
			DirAccess.remove_absolute(out)
		check(await until(func() -> bool: return bool(Game.flag(StringName("hang_" + way))), 25.0), "%s: the flag comes in the end" % way)
		await wait(4.0)
		check(seen.begun == from.begun + 1 and seen.over == from.over + 1 and not Story.in_cutscene, "%s: and no scene begins again: %s" % [way, seen])
		check(seen.went_on == from.went_on + 1 and not seen.early, "%s: what waited for its end went on once, and not before: %s" % [way, seen])
	await compare("hang")

## The cable comes out. Not for long: nobody is counted out. For longer: each side finds the other gone, and Moss joins again.
func cable() -> void:
	var out: String = side.folder.path_join("cable_out")
	await meet("go")
	var with: int = Coop.link.other
	var lost := [false]
	Coop.partner_left.connect(func() -> void: lost[0] = true, CONNECT_ONE_SHOT)
	Coop.link.lost.connect(func(_t: String) -> void: lost[0] = true, CONNECT_ONE_SHOT)
	if host:
		FileAccess.open(out, FileAccess.WRITE).store_string("x")
	await wait(9.0)
	if host:
		DirAccess.remove_absolute(out)
	await wait(4.0)
	check(not lost[0] and Coop.link.other == with and Coop.together(), "9 s without a cable, and they are still together")
	await compare("short")
	await meet("again")
	if host:
		FileAccess.open(out, FileAccess.WRITE).store_string("x")
	var from := Time.get_ticks_msec()
	check(await until(func() -> bool: return lost[0], CoopLink.SILENCE + 6.0), "without it for longer, the other is counted out")
	note("after %.1f s" % ((Time.get_ticks_msec() - from) / 1000.0))
	if host:
		check(me.alive and me.controlled and level.hud._open == null, "the host plays on")
		await meet("noticed")
		DirAccess.remove_absolute(out)
		await meet("in_again")
		check(await until(func() -> bool: return Coop.together() and Coop.link.other != with, 40.0), "Moss is back")
	else:
		check(await until(func() -> bool: return level.hud._open is CoopLostScreen, 6.0), "Moss is told")
		await meet("noticed")
		Game.to_title()
		check(await until(func() -> bool: return Game.level == null and not Game.is_busy(), 10.0), "and goes to the title")
		check(get_tree().current_scene._child == null and SaveFile.path == "user://save.json", "which is that of a solo game")
		await wait(0.5)
		check(Coop.join("127.0.0.1:%d" % side.port) == "", "asks to join again")
		await meet("in_again")
		check(await until(func() -> bool: return Coop.active, 25.0), "is let in")
	check(await settled(), "and both are in the level")
	await meet("back")
	await wait(0.5)
	await compare("back")

## One of the two stands still, for longer than SILENCE where it is loading, and nobody is taken to be gone.
func still() -> void:
	var with: int = Coop.link.other
	for one: String in ["guest", "host"]:
		await meet(one + "_plays")
		if side.who == one:
			OS.delay_msec(12000)
		else:
			await wait(13.0)
		check(Coop.link.other == with and Coop.together(), "still together after the %s stood still for 12 s in play" % one)
		await meet(one + "_loads")
		var was: int = Coop.tale.epoch
		if side.who == one:
			Game.level_started.connect(func(_l: Node) -> void: OS.delay_msec(30000), CONNECT_ONE_SHOT)
		if host:
			Game.enter_level(Game.level_id)
		check(await until(func() -> bool: return Coop.tale.epoch == was + 1 and not Game.is_busy(), 40.0), "both go into the level again")
		check(await settled(), "both are in it")
		check(Coop.link.other == with, "still together after the %s stood still for 30 s in loading" % one)
		await compare(one)

func rejoin() -> void:
	if side.who == "guest":
		await meet("go")
		# Gone without a word.
		print("DONE")
		OS.kill(OS.get_process_id())
		return
	if host:
		var switch: Switch = level.get_node("PowerSwitch")
		var old: int = Coop.link.other
		var said: Array[String] = []
		var hear := func(text: String, _icon: StringName) -> void: said.append(text)
		Game.toast.connect(hear)
		await meet("go")
		check(await until(func() -> bool: return "Moss left the game" in said, CoopLink.SILENCE + 4.0), "the host is told that Moss has left")
		check(said.any(func(t: String) -> bool: return t.begins_with("Solo routes open")), "and when there is a way through for one")
		Game.toast.disconnect(hear)
		check(me.alive and me.controlled, "the host plays on")
		await walk(Vector3(-3, 0, 5.6))
		if not switch.is_on:
			await press(switch)
		check(switch.is_on, "and changes the world meanwhile")
		level.hud._stop_for_player()
		check(get_tree().paused, "alone, a menu stops the world")
		FileAccess.open(side.folder.path_join("want_second"), FileAccess.WRITE).store_string("x")
		check(await until(func() -> bool: return Coop.link.other not in [0, old] and Coop.together(), 45.0), "somebody joins under way")
		check(not get_tree().paused and level.hud._open is PauseMenu, "and the world goes on for them, menu or not")
		(level.hud._open as Screen).close()
	else:
		Coop.link.failed.connect(func(why: String) -> void: note("not let in: " + why))
		check(Coop.join("127.0.0.1:%d" % side.port) == "", "a new process asks to join")
		check(await until(func() -> bool: return Coop.active, 25.0), "it is let in while the level is running")
		check(await settled(), "and loads the same level")
		check(await until(func() -> bool: return partner.visible and me.global_position.distance_to(partner.global_position) < 4.0, 3.0), "beside the host")
		check(level.get_node("PowerSwitch").is_on, "with the world as it now is")
		check(Game.loadout.has_weapon(&"rivet_gun"), "and what Moss carried")
		if "clues" in side.plan:
			_clue_kept("back in the game")
	await meet("in")
	await wait(0.5)
	var apart := me.global_position.distance_to(partner.global_position)
	check(apart > 0.8 and me.is_on_floor(), "they stand beside each other, on the floor (%.2f m apart)" % apart)
	await compare("rejoined")
	var door: Door = level.get_node("Door")
	if not host:
		await walk(Vector3(0, 0, 5.4))
		await press(door._handles[1])
	check(await until(func() -> bool: return door.is_open, 12.0), "and can use things")
	await meet("used")

func alone() -> void:
	if host:
		await meet("go")
		await until(func() -> bool: return FileAccess.file_exists(side.folder.path_join("saved")), 20.0)
		Game.to_title()
		check(await until(func() -> bool: return not Coop.active, 5.0), "the host leaves, and the session ends")
		check(SaveFile.path == "user://save.json", "the solo save is the one in use again")
		check(not FileAccess.file_exists("user://save.json"), "and was never written")
		await wait(2.0)
		return
	await meet("go")
	check(await until(func() -> bool: return Coop.tale.can_carry_on(), 10.0), "the guest has a copy of the last checkpoint")
	FileAccess.open(side.folder.path_join("saved"), FileAccess.WRITE).store_string("x")
	check(await until(func() -> bool: return level and level.hud and level.hud._open is CoopLostScreen, 10.0), "the guest is told at once that the host has gone")
	check(not Coop.active, "the guest's session has ended")
	FileAccess.open(CoopTale.SAVE, FileAccess.WRITE).store_string("{}")
	var lost: CoopLostScreen = level.hud._open
	lost._ask()
	check(lost._child is ConfirmScreen and FileAccess.get_file_as_string(CoopTale.SAVE) == "{}", "it asks before writing over a two-player save")
	var ask: ConfirmScreen = lost._child
	ask.close()
	ask.action.call()
	check(FileAccess.get_file_as_string(CoopTale.SAVE).length() > 10, "and then does")
	await until(func() -> bool: return Game.is_busy(), 3.0)
	check(await until(func() -> bool: return not Game.is_busy() and level != null and level.player != null, 30.0), "and can carry on alone")
	check(not level.player is CoopPlayer, "as in a solo game")
	check(level.get_node_or_null("ForOne") != null and level.get_node_or_null("ForTwo") == null, "with the level laid out for one")
	check(Game.loadout.has_weapon(&"rivet_gun"), "still armed")
	if "clues" in side.plan:
		_clue_kept("alone")

## A guest that means harm: everything it can send is sent wrong, and the host must not mind.
func hostile() -> void:
	hold_resident(true)
	var foe: Enemy = get_tree().get_first_node_in_group(&"enemy")
	print("ERRORS expected")
	await meet("go")
	var was := {health = foe.health, loadout = Game.loadout.to_dict(), door = level.get_node("Door").is_open, level = level}
	if not host:
		var at: int = Coop.tale.epoch
		var people: Node = Coop.people
		var junk: Array = [null, true, -1, 1 << 60, NAN, INF, "", "x".repeat(3000), &"free", Vector3(INF, NAN, 0), Vector3.ONE * 1e30, [], [[[[[[[[1]]]]]]]],
			{a = {b = 1}}, PackedByteArray([1, 2, 3]), PackedFloat32Array([NAN]), Color(NAN, 0, 0), NodePath("/root"), range(3000)]
		var calls := {
			people = [[&"_stand", 1], [&"_did", 3], [&"_noise", 3], [&"_help", 1], [&"_use", 2], [&"_strike", 10], [&"_left", 6], [&"_buy", 3]],
			world = [[&"_ask", 4], [&"_ask_often", 4]],
			tale = [[&"_arrived", 1], [&"_done_here", 1], [&"_hold", 1]],
			echo = [[&"_seen", 2], [&"_heard", 2]],
			link = [[&"_tick", 2], [&"_told_trip", 1]]}
		for part: String in calls:
			for c: Array in calls[part]:
				for j: Variant in junk:
					# Wrong all through, and wrong behind a right beginning.
					var all := []
					all.resize(c[1])
					all.fill(j)
					Coop.get(part).callv(&"rpc_id", [1, c[0]] + all)
					all[0] = at
					if c[1] > 1 and part != "link":
						Coop.get(part).callv(&"rpc_id", [1, c[0]] + all)
				# The wrong number of them.
				Coop.get(part).rpc_id(1, c[0], 1, 2, 3, 4, 5, 6, 7)
			await wait(1.05)
		for what: StringName in [&"fire", &"flare", &"point", &"gesture", &"fall", &"rise", &"queue_free", &"free"]:
			for j: Variant in junk:
				people.rpc_id(1, &"_did", at, what, j)
			await wait(0.4)
		await wait(1.0)
		# Well made, but not theirs to ask.
		for path: String in ["/root/Game", "..", "../../Game", ".", "", "Fight", "Door", "Player", "Partner", "Fight/Resident", "PowerSwitch/../Door"]:
			people.rpc_id(1, &"_use", at, path)
			for what: StringName in [&"queue_free", &"free", &"open", &"set_script", &"kick"]:
				Coop.world.rpc_id(1, &"_ask", at, path, what, null)
			people.rpc_id(1, &"_strike", at, 0, path, false, 1e9, &"rivet", me.global_position, Vector3.UP, &"head", 1e9)
		await wait(1.05)
		# From across the level, with a gun that is not carried, and of a strength no gun has.
		var id: int = Coop.foes.id_of(foe)
		people.rpc_id(1, &"_strike", at, id, "", false, 1e9, &"spanner", foe.global_position, Vector3.UP, &"head", 9.0)
		people.rpc_id(1, &"_strike", at, id, "", false, 50.0, &"plasma", foe.global_position, Vector3.UP, &"head", 9.0)
		people.rpc_id(1, &"_strike", at, id, "", false, 50.0, &"blast", foe.global_position, Vector3.UP, &"head", 9.0)
		people.rpc_id(1, &"_left", at, {}, {rivets = 999999}, 999, 999, &"foreman")
		# The host's own words, said by the guest.
		Coop.tale.rpc_id(1, &"_begin", 99, {evil = true}, "Evil", Transform3D.IDENTITY)
		people.rpc_id(1, &"_hurt", at, 1e9, &"melee", Vector3.ZERO, Vector3.UP, 0.0, 0)
		people.rpc_id(1, &"_place", at, Transform3D(Basis(), Vector3.ONE * 500.0))
		Coop.world.rpc_id(1, &"_tell", at, "Door", &"open", null)
		await wait(1.05)
		for i in 4000:
			people.rpc_id(1, &"_noise", at, me.global_position, 60.0)
			Coop.world.rpc_id(1, &"_ask", at, "Valve", &"kick", null)
		await wait(1.0)
	await meet("sent")
	print("ERRORS over")
	await wait(1.2)
	if host:
		check(level == was.level and is_instance_valid(level), "the host is still in its level")
		check(me.alive and me.health == 100.0, "unhurt")
		check(is_instance_valid(foe) and foe.health == was.health, "the enemy across the level is unhurt")
		check(level.get_node("Door").is_open == was.door, "the door is as it was")
		check(not Game.flags.has("evil") and Game.objective != "Evil", "so is the story")
		check(Game.loadout.to_dict() == was.loadout, "and what the host carries")
		check(Coop.people.theirs.injectors <= Loadout.MAX_INJECTORS + maxi(1, Meals.pockets(1)) and Coop.people.theirs.reserve.rivets <= Loadout.MAX_RESERVE[&"rivets"], "nobody carries more than fits")
	check(Coop.together(), "and the two are still together")
	await meet("over")

## Any level of the game: work everything in it that can be worked, and see that both still agree.
## Join, and open the level that was asked for.
func _in_there(guns: Array[StringName] = [&"spanner", &"rivet_gun", &"breacher"]) -> bool:
	impatient()
	if host:
		check(Coop.open_game(side.port) == "", "the host opens a game")
		await meet("open")
		await until(func() -> bool: return Coop.link.other != 0, 15.0)
		for id in guns:
			Game.loadout.give_weapon(id)
			Game.loadout.loaded[id] = 12
		if guns.size() > 1:
			Game.loadout.reserve = {rivets = 120, shells = 40}
		Game.start_level(side.real)
	else:
		await meet("open")
		Coop.join("127.0.0.1:%d" % side.port)
	if not check(await until(func() -> bool: return settled_now() and level != null, 90.0), "both are in %s" % side.real):
		return false
	await sit_through()
	await meet("in")
	return true

## The first seconds of a level: when each has what. WAYS: a new game; "saved", the host carries on a saved one; "again", the guest
## comes back into one that goes on.
func first() -> void:
	impatient()
	var still := float(OS.get_environment("STILL"))
	Game.entering.connect(func(_id: StringName) -> void:
		await wait(0.2)
		OS.delay_msec(int(still * 1000.0)))
	# The guest is there, and stands still again and again for its first pictures, as with a slow card
	var draws := float(OS.get_environment("DRAWS"))
	if not host and draws > 0.0:
		Game.level_started.connect(func(_level: Node) -> void:
			# Without a screen the first pictures are three
			while Game.drawing:
				OS.delay_msec(int(draws * 1000.0 / 3.0))
				await get_tree().process_frame)
	# The line fails for a moment, just as the host tells where the game is
	var blink := float(OS.get_environment("BLINK"))
	if host and blink > 0.0:
		Coop.tale.readied.connect(func() -> void:
			var out: String = side.folder.path_join("cable_out")
			FileAccess.open(out, FileAccess.WRITE).store_string("x")
			await wait(blink)
			DirAccess.remove_absolute(out))
	await _host_and_guest(func() -> void:
		if side.real == "l1_station":
			Game.new_game(Tuning.STANDARD)
		else:
			Game.start_level(side.real))
	await _watch("new")
	var ways := OS.get_environment("WAYS").split("+")
	if "saved" in ways:
		var marks := level.find_children("*", "Checkpoint", true, false)
		var mark: Checkpoint = marks[marks.size() / 2]
		me.place(Transform3D(Basis(), mark.global_position + Vector3(0.7 if host else -0.7, 0.2, 0)))
		await wait(1.0)
		if host and Game.checkpoint_id != StringName(level.get_path_to(mark)):
			mark.activate()
		await wait(2.0)
		note("saved at %s, %s" % [Game.checkpoint_id, Game.objective])
		await meet("saved")
		if host:
			await wait(0.5)
		Game.to_title()
		await until(func() -> bool: return Game.level == null and not Game.is_busy() and not Coop.active, 15.0)
		await wait(1.0)
		await _host_and_guest(Game.continue_game, "_saved")
		await _watch("saved")
	if "again" in ways:
		if not host:
			Game.to_title()
			await until(func() -> bool: return Game.level == null and not Game.is_busy(), 15.0)
			await wait(1.0)
		else:
			await until(func() -> bool: return Coop.link.other == 0, 30.0)
		await meet("gone")
		if not host:
			Coop.join("127.0.0.1:%d" % side.port)
		await until(func() -> bool: return Coop.link.other != 0, 25.0)
		await _watch("again")
	_in_time()

## Guest: seconds from the last picture of a loading until it was told where the game is, one for each of the loadings.
var _told: Array[float] = []

## A packet that gets lost just then makes one of the loadings a second or two longer, and that is chance. What is slow by itself is
## slow in all of them: so the middle one counts. whole.list runs it in real time:
## hurried, on a busy machine, the middle one came to 2.9 s with nothing wrong.
## A single one of up to 12 s that is red in _watch is known (28 December): while it loads, the line comes to believe that it must wait 10 s
## before it sends a lost packet again, and one lost just then holds up all that follows. Rare, and nothing is missing in the end.
func _in_time() -> void:
	if host:
		return
	_told.sort()
	var middle := _told[_told.size() / 2]
	check(middle < 2.5 + 4.0 * Coop.link.round_trip, "mostly told %.1f s after the last picture of the loading, with %d ms there and back" % [middle, Coop.link.round_trip * 1000.0])

func _host_and_guest(start: Callable, name_ := "") -> void:
	if host:
		check(Coop.open_game(side.port) == "", "the host opens a game")
	await meet("open" + name_)
	if not host:
		Coop.join("127.0.0.1:%d" % side.port)
	check(await until(func() -> bool: return Coop.link.other != 0, 20.0), "they are together")
	if host:
		await wait(1.0)
		start.call()

## When each has what, counted from its level's being there, and what both know when nothing has come for 12 s.
func _watch(way: String) -> void:
	await until(func() -> bool: return is_instance_valid(Game.level) and Coop.active and Coop.tale._here_now, 90.0)
	var from := Time.get_ticks_msec()
	var was := {}
	var course: Array = []
	var peer: ENetPacketPeer = Coop.link._peer.get_peer(Coop.link.other)
	var slow := 0
	var last := from
	var seen := 0.0		# when everything had been drawn once under the black, and when all was known
	var knew := 0.0
	# Not by the clock: a picture that stood still is no quiet time
	var quiet := 0.0
	while is_instance_valid(level) and Time.get_ticks_msec() - from < 90000 and (quiet < 12.0 or not Game.objective or not Coop.tale.settled()):
		var again := int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + 4.0 * peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))
		slow = maxi(slow, again)
		var now := {loading = Game.is_busy(), drawing = Game.drawing, settled = Coop.tale.settled(), objective = Game.objective, known = Coop.foes.count(),
			there = level.find_children("*", "Enemy", true, false).size(), movers = Coop.world.movers.size(), scene = String(Coop.tale._scene),
			partner = is_instance_valid(partner) and partner.visible, moves = is_instance_valid(me) and me.controlled}
		for k: String in now:
			if was.get(k) != now[k]:
				last = Time.get_ticks_msec()
				quiet = 0.0
				if k == "drawing":
					seen = (last - from) / 1000.0
				elif k == "settled" and now[k]:
					knew = (last - from) / 1000.0
				course.append("%s %.2f s  %s: %s%s" % [way, (last - from) / 1000.0, k, now[k], "; a lost packet again after %d ms" % again if k in ["settled", "loading"] else ""])
		was = now
		await get_tree().process_frame
		quiet += minf(get_process_delta_time(), 0.1)
	for line: String in course:
		note(line)
	note("%s: a lost packet is sent again after up to %d ms" % [way, slow])
	# Each of the two asks the line for up to 3 s. That is for a line which stays bad, not for one that is only long: see _in_time
	if not host:
		_told.append(knew - seen)
		check(knew - seen < 6.0 + 4.0 * Coop.link.round_trip, "%s: told %.1f s after the last picture of the loading, with %d ms there and back" % [way, knew - seen, Coop.link.round_trip * 1000.0])
	await meet("looked_" + way)
	await compare(way)

func real() -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	await compare("start")
	note("%d things are moved by the host" % Coop.world.movers.size())
	# Two find the ladder to Station Nine's safe room bolted until the tunnel is done; pair_walk.gd does it, and tries the hatch
	if side.real == "l1_station":
		level.find_child("PairTunnel", true, false).hatch.queue_free()
	for on: Ladder in level.find_children("*", "Ladder", true, false):
		await climbs(on)
	if host:
		for node in level.find_children("*", "", true, false):
			if not is_instance_valid(node) or not node.is_inside_tree():
				continue
			if node is Switch and node.can_use(me) and node.ready_to_use():
				node.use(me)
			elif node is Door and not node.locked():
				node.toggle()
			elif node is ElevatorPlatform or node.has_method(&"go") and node is AnimatableBody3D:
				if node is ElevatorPlatform:
					node.go()
				else:
					node.go(1)
			else:
				continue
			await wait(0.1)
	await meet("worked")
	await sit_through()
	await compare("worked")
	var zones := level.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is EncounterZone)
	for i in mini(zones.size(), 3):
		await meet("zone%d" % i)
		var zone: EncounterZone = zones[i]
		me.place(Transform3D(Basis(), zone.global_position + Vector3(1.0 if host else -1.0, 0.3, 0)))
		if host:
			zone.start()
		var bot := Bot.new()
		bot.setup(me, &"competent", i + (5 if host else 9))
		add_child(bot)
		await until(func() -> bool: return zone.done, 14.0)
		bot.queue_free()
		await _same_foes(zone.name)
		note("%s: %s, %d alive" % [zone.name, "won" if zone.done else "still going", Coop.foes.count()])
	await _sleepers()
	await _bosses()
	await meet("fought")
	await compare("fought")
	var theirs := await swap("scenes", {ids = _scenes})
	check(theirs.ids == _scenes, "both saw the same scenes: %s, %s" % [_scenes, theirs.ids])

## Fights that the level keeps asleep until somebody comes by.
func _sleepers() -> void:
	if side.real != "l2_workings":
		return
	if host:
		me.place(Transform3D(Basis(), Vector3(0, 0.3, 9)))
	for id: StringName in level.get("SLEEPERS"):
		var zone: EncounterZone = level.get_node("Play/" + id)
		await meet(id)
		var them := zone.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.alive)
		if not them:
			note("%s: nobody left" % id)
			continue
		# The guest goes ahead; the host stays in the yard.
		if not host:
			me.place(Transform3D(Basis(), them[0].global_position + Vector3(-2.0, 0.3, 0)))
		check(await until(func() -> bool: return them.all(func(e: Variant) -> bool: return _there(e))), "%s: awake, in sight and can be hit, though only the guest is there" % id)
		await _same_foes(id)

## Both must stand on the lift, or it waits or comes back.
func _lift_for_two() -> void:
	var lift: WorkingsLift = level.get("lift")
	var lever: Interactable = level.get("lever")
	var on := func() -> void: me.place(Transform3D(Basis(), lift.global_position + Vector3(0.9 if host else -0.9, 0.1, 0.9)))
	var off := Transform3D(Basis(), Vector3(0, 0.3, 9))
	await meet("lift")
	if host:
		Game.set_flag(&"l2_power")
		on.call()
	else:
		me.place(off)
	check(await until(func() -> bool: return lever.prompt(me).ends_with("Wait for " + Coop.partner_name())), "the lever asks to wait for the other: %s" % lever.prompt(me))
	await meet("lift_one")
	if host:
		lever.use(me)
	await wait(1.0)
	check(not lift.moving and absf(lift.position.y) < 0.02, "and does not start with one")
	await meet("lift_two")
	on.call()
	check(await until(func() -> bool: return lever.prompt(me).ends_with("Take the lift down")), "with both there it offers the ride")
	await meet("lift_go")
	if not host:
		Coop.people.use(lever)
	check(await until(func() -> bool: return lift.position.y < -0.3), "the guest starts it")
	if not host:
		me.place(off)
	check(await until(func() -> bool: return lift.position.y > -0.02 and lift.stop == 0 and not lift.moving, 15.0), "it comes back for the guest, who stepped off, and both know it is at the top")
	await meet("lift_again")
	on.call()
	await wait(1.0)
	await meet("lift_down")
	if host:
		lever.use(me)
	check(await until(func() -> bool: return lift.stop == 1 and lift.position.y < -35.9, 40.0), "it takes both down")
	check(me.global_position.y < -35.0 and partner.global_position.y < -35.0, "both are down there, at %s and %s" % [me.global_position, partner.global_position])

## Seen, solid and known to weapons, aim assist and the rest.
func _there(e: Variant) -> bool:
	if not is_instance_valid(e) or not e.alive:
		return true
	return Coop.foes.id_of(e) > 0 and e.is_in_group(&"enemy") and e.can_process() and e.is_visible_in_tree() \
		and e.model.hitboxes.any(func(b: Variant) -> bool: return is_instance_valid(b) and b.collision_layer == Layers.HITBOX)

func _beside(boss: Boss) -> void:
	me.place(Transform3D(Basis(), boss.global_position + boss.global_basis.z.rotated(Vector3.UP, 0.4 if host else -0.4) * -7.0 + Vector3.UP * 0.5))

## The levels' own bosses, begun as their scripts do it.
func _bosses() -> void:
	var names := {l2_workings = "Foreman", l5_engine = "Brood", heights = "HeightsHaldie"}
	if not names.has(side.real):
		return
	if side.real == "l2_workings":
		await _lift_for_two()
	await meet("boss")
	var boss: Boss = level.find_children("*", names[side.real], true, false).front()
	if not check(boss != null, "the boss is in the level"):
		return
	if side.real == "l2_workings" and not host:
		me.place(Transform3D(Basis(), Vector3(0, -35.7, 8.0)))
	if side.real == "l5_engine":
		# She sleeps until both are down in the ring with her
		me.place(Transform3D(Basis(), Vector3(0 if host else 3, 1.8, 24)))
		await wait(0.6 + Coop.link.round_trip)
		await meet("in_the_ring")
	if host:
		match side.real:
			"l5_engine":
				for i in 3:
					Game.set_flag(StringName("l5_feed_%d" % (i + 1)))
				level.call(&"_wake_brood")
			"heights":
				(level.find_children("*", "HeightsParade", true, false)[0] as HeightsParade).start()
	check(await until(func() -> bool: return not Story.in_cutscene and _there(boss), 45.0), "%s is awake, in sight and can be hit" % boss.title)
	await meet("boss_awake")
	_beside(boss)
	check(await until(func() -> bool: return Game.boss == boss), "both are shown how %s does" % boss.title)
	await _same_foes(boss.title)
	# Each in turn hurts it, where a shot at the middle of it lands.
	for who: String in ["guest", "host"]:
		await meet("boss_hit_" + who)
		var before := boss.health
		if side.who == who:
			var struck := false
			for turn in 40:
				if turn % 8 == 0:
					_beside(boss)
					await wait(0.3)
				var from := me.global_position + Vector3.UP * 1.6
				var to := boss.global_position + Vector3.UP * boss.body_height * 0.5
				var ray := PhysicsRayQueryParameters3D.create(from, from + (to - from) * 1.5, Layers.HITBOX)
				ray.collide_with_areas = true
				var met := me.get_world_3d().direct_space_state.intersect_ray(ray)
				if met and met.collider is Hitbox and met.collider.owner_body == boss:
					struck = true
					met.collider.take_hit(Hit.make(40.0, &"rivet", me, met.position, to - from, 1.0))
					if boss.health < before - 1.0:
						break
				await wait(0.25)
			check(struck, "a shot at %s finds it" % boss.title)
		check(await until(func() -> bool: return not is_instance_valid(boss) or boss.health < before - 1.0, 12.0), "%s is hurt by the %s, for both" % [boss.title, who])
	await meet("boss_hurt")
	if host:
		await wait(2.2)
		for turn in 30:
			if not is_instance_valid(boss) or not boss.alive:
				break
			boss.open = 5.0
			boss.take_hit(Hit.make(9999.0, &"blast", me, boss.global_position, Vector3.UP, 2.0))
			await wait(1.0)
	check(await until(func() -> bool: return not is_instance_valid(boss) or not boss.alive, 40.0), "%s is dead for both" % boss.title)
	check(await until(func() -> bool: return Game.boss == null), "and its bar is gone")
	if side.real == "heights":
		# The puppet has no bones for coop/tests/pair_bodies.gd to look at. Its last clip takes some seconds.
		await wait(6.0)
		check(not is_instance_valid(boss) or (boss.model as HeightsHaldieModel)._clip == &"death_a", "and he lies as he fell")
	await sit_through()

## In the middle of a fight: every enemy is there for both, in one place, as badly hurt. The guest sees all a moment later, so
## one that is just dropping in or being hit may differ once; twice running is wrong.
func _same_foes(fight: String) -> void:
	var worst := {}
	for turn in 7:
		await meet("%s_foes%d" % [fight, turn])
		var mine := {}
		for id: int in Coop.foes.roll():
			var e := Coop.foes.foe(id) as Enemy
			if e:
				mine[id] = [e.global_position, e.health / e.max_health]
		var theirs := await swap("%s_foes%d" % [fight, turn], mine)
		var wrong := {}
		for id: int in mine.keys() + theirs.keys():
			if not theirs.has(id) or not mine.has(id):
				wrong[id] = "%d is only %s" % [id, "here" if mine.has(id) else "there"]
			elif mine[id][0].distance_to(theirs[id][0]) > 3.0 or absf(mine[id][1] - theirs[id][1]) > 0.15:
				wrong[id] = "%d: %s here, %s there" % [id, mine[id], theirs[id]]
		var again := {}
		for id: int in wrong:
			if worst.has(id) or turn == 0:
				again[id] = wrong[id]
		worst = wrong
		if turn > 0 and again.is_empty() or wrong.is_empty():
			worst = {}
			break
		# A wave that arrives in the middle of this comes one by one: once more when it is over
		await wait(4.0 if turn == 4 else 0.4)
		if worst and turn == 4:
			note("%s: not the same yet: %s" % [fight, ", ".join(PackedStringArray(worst.values()))])
	check(worst.is_empty(), "%s: every enemy is in the same place and as badly hurt for both %s" % [fight, ", ".join(PackedStringArray(worst.values()))])

## Any scenes that are playing or about to: see impatient().
func sit_through() -> void:
	await wait(2.0)
	check(await until(func() -> bool: return not Story.in_cutscene, 25.0), "a scene is skipped by both")
	await wait(1.0)

var _scenes: Array[StringName] = []
var _impatient := false
var _skipping := false

## Holds the button through every scene from here on, and remembers which there were.
func impatient() -> void:
	_impatient = true
	Story.cutscene_started.connect(func(id: StringName) -> void: _scenes.append(id))

func _process(_delta: float) -> void:
	if _impatient and _skipping != Story.in_cutscene:
		_skipping = Story.in_cutscene
		key(KEY_E, _skipping)

func settled_now() -> bool:
	return Coop.together() and Coop.tale.settled() and not Game.is_busy() and not Story.in_cutscene

# ---- the ending --------------------------------------------------------

## What the guest says for certain hangs just as the level begins. Nobody may have their hands free before both levels run: a breaker thrown
## then would be up and never count.
func early() -> void:
	impatient()
	var out: String = side.folder.path_join("answers_out")
	if not host:
		Coop.tale.readied.connect(func() -> void: FileAccess.open(out, FileAccess.WRITE).store_string("x"), CONNECT_ONE_SHOT)
	await _host_and_guest(func() -> void: Game.new_game(Tuning.STANDARD))
	check(await until(func() -> bool: return FileAccess.file_exists(out), 90.0), "the guest has been told, and its answers hang")
	var from := Time.get_ticks_msec()
	var free := false
	while Time.get_ticks_msec() - from < 4000:
		free = free or is_instance_valid(me) and me.controlled and not get_tree().paused and not Game.is_busy()
		await get_tree().process_frame
	check(not free and not Coop.tale.begun(), "nobody is let go yet")
	await meet("held")
	if host:
		DirAccess.remove_absolute(out)
	check(await until(func() -> bool: return settled_now() and Coop.tale.begun() and me.controlled and not get_tree().paused, 40.0), "then both are")
	await meet("free")
	var was := Game.objective
	if not host:
		var breaker: Switch
		for node: Switch in level.find_children("*", "Switch", true, false):
			if node.flag == &"l1_dorms":
				breaker = node
		me.invulnerable = true
		me.place(Transform3D(Basis(), breaker.global_position + breaker.global_basis.z * 0.9 - Vector3.UP * 1.2))
		await wait(1.0)
		Coop.people.use(breaker)
	check(await until(func() -> bool: return bool(Game.flag(&"l1_dorms"))), "the guest throws a breaker")
	check(await until(func() -> bool: return Game.objective != was and Game.objective.contains("1 of 3")), "and it counts: %s" % Game.objective)
	await compare("early")

## The main switch of Station Nine by the host's hand: its scene once for both.
func power() -> void:
	if not await _in_there():
		return
	_impatient = false
	me.invulnerable = true
	await wait(1.0)
	var seen := [0, 0]
	Story.cutscene_started.connect(func(_id: StringName) -> void: seen[0] += 1)
	Story.cutscene_finished.connect(func(_id: StringName) -> void: seen[1] += 1)
	await meet("switch")
	if host:
		Game.set_flag(&"l1_breakers")
		(level.get_node("Play/MainSwitch") as Switch).use(me)
	check(await until(func() -> bool: return Story.in_cutscene), "the scene plays for both")
	await wait(3.0)
	check(Story.in_cutscene and seen == [1, 0], "and goes on, begun once: %s" % [seen])
	await meet("on")
	if host:
		Story.end_cutscene()
	check(await until(func() -> bool: return not Story.in_cutscene and me.controlled), "it ends for both")
	check(await until(func() -> bool: return bool(Game.flag(&"l1_awake"))), "and the station is awake")
	await wait(3.0)
	check(seen == [1, 1], "it was one scene: %s" % [seen])
	await compare("power")

## Skipped by the two at the start, among friends, while she rises, at the rail, as she dives and by the radio; then as the
## level itself plays it.
func ending() -> void:
	if not await _in_there():
		return
	_impatient = false
	me.invulnerable = true
	for at: float in [0.5, 9.0, 36.0, 45.5, 60.0, 72.0]:
		await _skip_ending(at, func() -> void: Story.cutscene(&"cs_ending"))
		check(await until(func() -> bool: return me.controlled), "both can move again")
		check(get_viewport().get_camera_3d() == me.view.camera, "and see with their own eyes")
	await compare("after")
	await _skip_ending(20.0, func() -> void: level._aboard())
	check(await until(func() -> bool:
		if Engine.get_process_frames() % 30 == 0:
			key(KEY_E, Engine.get_process_frames() % 60 == 0)
		return level.hud._open is Summary, 60.0), "both come to the summary")
	key(KEY_E, false)

func _skip_ending(at: float, begin: Callable) -> void:
	await meet("begin%d" % at)
	var before := _cast()
	if host:
		begin.call()
	if not check(await until(func() -> bool: return Story.in_cutscene, 30.0), "the ending plays for both"):
		return
	Engine.time_scale = 4.0
	await get_tree().create_timer(at, true).timeout
	Engine.time_scale = 1.0
	await meet("there%d" % at)
	if host:
		key(KEY_E, true)
		await wait(1.5)
	check(Story.in_cutscene, "one alone cannot skip it at %.1f s" % at)
	await meet("alone%d" % at)
	key(KEY_E, true)
	check(await until(func() -> bool: return not Story.in_cutscene, 6.0), "both together can")
	key(KEY_E, false)
	await wait(0.3)
	check(_cast() == before and not (level.get("ending") as Node3D).visible, "nothing of it is left")

func _cast() -> int:
	return level.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is CoopExtra or n is Actor or n is Staging).size()

# ---- ways out ----------------------------------------------------------

## The cable car behind the Kettle on the way back from the Heights: the guest pays, both see it open, and it goes with both.
func cable_down() -> void:
	if not await _in_there():
		return
	if host:
		Game.start_level(&"kettle", 3)
	check(await until(func() -> bool: return settled_now() and level is Kettle and (level as Kettle).visit == 2, 60.0), "both are there in the evening")
	await sit_through()
	await meet("evening")
	me.invulnerable = true
	var far := me.global_transform
	var car: HeightsCableCar = level.find_child("CableCar", true, false)
	var slot: KettleSlot = level.find_child("TokenSlot", true, false)
	check(not car.open, "shut before it is paid")
	# Both come with the soup of the level before in them, and choose tea now
	me.health = Player.MAX_HEALTH + Meals.SOUP
	Game.loadout.health = me.health
	if host:
		Coop.people.theirs.health = me.health
	await meet("fed")
	await _have("tea", Game.loadout.injectors)
	await meet("tea")
	Game.toast.connect(func(text: String, _icon: StringName) -> void: _toasts.append(text))
	if not host:
		_stand(slot.global_position + Vector3(0.3, -1.1, 0.9))
		await wait(1.0)
		Coop.people.use(slot)
	check(await until(func() -> bool: return bool(Game.flag(KettleSlot.PAID))), "the guest puts in the tokens")
	check(await until(func() -> bool: return car.open), "its gate opens on both machines")
	check(not slot.can_use(me), "and nobody is asked again")
	await wait(1.5)
	await _on_foot(car._pad, far, func() -> bool: return car.away)
	check(await until(func() -> bool: return me.global_position.y < -2.0, 8.0), "it takes both down, here to %.1f" % me.global_position.y)
	check(await until(func() -> bool: return Game.level_id == &"l2_workings" and settled_now(), 60.0), "to the Workings")
	# The host has been down in between, and is up again with less
	check(is_equal_approx(me.health, Player.MAX_HEALTH) or host and me.health < Player.MAX_HEALTH, "with tea in them and no soup: %.0f health" % me.health)
	check(not host or is_equal_approx(Coop.people.theirs.health, Player.MAX_HEALTH), "nor is there any in what the host keeps for the guest: %.0f" % Coop.people.theirs.health)
	await meet("below")

## The way out of a level waits until both are there and on their feet.
func way_out() -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	var far := me.global_transform
	Game.toast.connect(func(text: String, _icon: StringName) -> void: _toasts.append(text))
	match side.real:
		"kettle":
			# It has no last page: both are simply in the Heights next
			var door: Interactable = level.find_children("*", "KettleExit", true, false).filter(func(d: KettleExit) -> bool: return d.is_the_way())[0]
			await _by_hand(door, far, door.to_global(Vector3(0.35 if host else -0.35, 0.1, -1.1)), func() -> bool: return Game.level_id == &"heights")
		"heights":
			await _heights_gate()
			await _on_foot(level.get_node("Play/WayOut"), Transform3D(far.basis, Vector3(50, 0.1, 0)), func() -> bool: return level.finished)
		"garden":
			Game.set_flag(&"garden_open")
			await _on_foot(level.find_child("Leave", true, false), far, func() -> bool: return level.finished)
		"l4_fever":
			await _on_foot(level.find_child("TheEnd", true, false), far, func() -> bool: return level.finished)
		"topside":
			var hole: TopsideBlowhole = level.find_child("Blowhole", true, false)
			for f: StringName in [&"topside_saddle", &"topside_drill", &"puzzle_lens", &"topside_rope", &"topside_biscuit"]:
				Game.set_flag(f)
			await sit_through()
			check(await until(func() -> bool: return hole.open > 0.9 and hole._why_not() == "", 40.0), "the way down is open")
			await _by_hand(hole._rope, far, hole._rope.global_position + Vector3(0.6, -0.3, 0.7 if host else -0.7), func() -> bool: return level.finished)
		"l3_cisterns":
			var stand: CisternFinale = level.get("_finale")
			await _down_at_the_end(func() -> void:
				# The stand is the host's; the guest is told
				if host:
					stand._player = me
					stand._stop(), func() -> bool: return &"cs_eye" in _scenes)
		"l5_engine":
			await _down_at_the_end(func() -> void: level.call(&"_said_go"), func() -> bool: return bool(Game.flag(&"l5_answered")))
			var rope: Interactable = level.get_node("Play/RopeUse")
			me.place(Transform3D(Basis(), rope.global_position + Vector3(0.8, 0.5, 0.0)) if host else far)
			check(await until(func() -> bool: return not rope.everyone_here()), "the rope waits for the other")

var _toasts: Array[String] = []

func _stand(at: Vector3) -> void:
	me.velocity = Vector3.ZERO
	me.place(Transform3D(me.global_basis, at))

## A way out with a button: neither one alone nor two of whom one is down.
func _by_hand(door: Interactable, far: Transform3D, near: Vector3, gone: Callable) -> void:
	var asks := "Wait for " + Coop.partner_name()
	for turn in 2:
		await meet("door%d" % turn)
		if host == (turn == 0):
			_stand(near)
		else:
			me.place(far)
		check(await until(func() -> bool: return door.prompt(me) == asks), "with only one there it says '%s'" % door.prompt(me))
		await meet("asked%d" % turn)
		if host and turn == 0:
			door.use(me)
		elif not host and turn == 1:
			Coop.people.use(door)
		await wait(1.5)
		check(not gone.call(), "and lets nobody through")
	await meet("together")
	_stand(near)
	check(await until(func() -> bool: return door.prompt(me) != asks), "with both there it says '%s'" % door.prompt(me))
	await _fall()
	check(await until(func() -> bool: return door.prompt(me) == asks), "with the host down it waits again")
	await _rise()
	await until(func() -> bool: return door.can_use(me) and door.ready_to_use() and door.prompt(me) != asks, 20.0)
	await meet("up_again")
	if not host:
		Coop.people.use(door)
	check(await until(gone, 20.0), "and then the guest opens it for both")
	# Whoever is done leaves the game, and takes along what the other has not heard yet
	await meet("left")

## A way out that is walked into.
func _on_foot(door: TriggerVolume, far: Transform3D, gone: Callable) -> void:
	var at := door.global_position + Vector3(0.4 if host else -0.4, 0.1 - door.size.y * 0.35, 0)
	for turn in 2:
		await meet("way%d" % turn)
		if host == (turn == 0):
			_stand(at)
		else:
			me.place(far)
		_toasts.clear()
		if host:
			check(await until(func() -> bool: return door.has_player()), "one is there")
		await wait(1.5)
		check(not gone.call(), "and the way out waits")
		check(_toasts.has("Wait for " + Coop.partner_name()) == (host == (turn == 0)), "whoever is in it is told so: %s" % [_toasts])
	await meet("alone_no_more")
	if host:
		me.invulnerable = false
		await _hurt()
		check(me.down, "the host is down")
	await meet("host_down")
	_stand(at)
	await wait(2.0)
	check(not gone.call(), "with both there and one of them down it still waits")
	await _rise()
	check(await until(gone, 12.0), "and then both leave")
	await meet("left")

## The turnstile lets each of them in and neither out, whatever the other does, until the parade is over.
func _heights_gate() -> void:
	var gate: HeightsGate = level.get_node("Play/Gate")
	if host:
		Game.set_flag(&"heights_seen_sea")
	await wait(0.5 + Coop.link.round_trip)
	_toasts.clear()
	await meet("in the passage")
	await wait(1.5)
	check(not level.finished and not _toasts.any(func(t: String) -> bool: return t.begins_with("Wait")), "at the start the end of the passage is nothing: %s" % [_toasts])
	for turn in 2:
		await meet("in%d" % turn)
		var comes := host == (turn == 0)
		if comes:
			_stand(Vector3(66, 0.1, 0.1))
		elif turn == 0:
			_stand(Vector3(57.0, 0.1, 0.1))
		await meet("facing%d" % turn)
		await wait(0.3)
		if comes:
			# The other one pushes against it all the while
			await wait(1.0)
			me.view.set_facing(PI * 0.5, 0.0)
			key(KEY_W, true)
			check(await until(func() -> bool: return me.global_position.x < 57.5, 4.0), "whoever comes from outside is let in, at %s" % me.global_position)
			key(KEY_W, false)
			await meet("through%d" % turn)
		else:
			me.view.set_facing(-PI * 0.5, 0.0)
			key(KEY_W, true)
			await meet("through%d" % turn)
			await wait(1.0)
			key(KEY_W, false)
			check(me.global_position.x < gate.global_position.x, "and nobody gets out past them, at %s" % me.global_position)
	await meet("both in")
	me.view.set_facing(-PI * 0.5, 0.0)
	key(KEY_W, true)
	await wait(2.5)
	key(KEY_W, false)
	check(me.global_position.x < gate.global_position.x and not gate.open, "nor alone, at %s" % me.global_position)
	if host:
		Game.set_flag(&"heights_parade_done")
		Game.set_objective(HeightsLevel.goal())
	check(await until(func() -> bool: return gate.open and gate._shape.disabled, 20.0), "after the parade it opens on both machines")
	check((level.get_node("Play/BearingOut") as ObjectiveMarker).active and Game.objective == HeightsLevel.goal(), "and the way leads there: '%s'" % Game.objective)

## Up the stairs again after it all, by two: nothing begins anew, and the plate by the door waits for both.
func stairs() -> void:
	const HERE := "Play/CheckStairs"
	const THERE := "Play/StopStaff"
	if not await _in_there():
		return
	Game.toast.connect(func(text: String, _icon: StringName) -> void: _toasts.append(text))
	if host:
		for flag: StringName in [&"heights_seen_sea", &"heights_arcade_done", &"heights_all_tokens", &"heights_parade_done", &"said_dh_parade", &"said_dh_leave", &"saved_dobbs"] + HeightsLevel.TOKENS:
			Game.set_flag(flag)
		Game.note_cleared(&"heights", Vector2i.ZERO)
		Game.start_level(&"kettle", Game.place_of("kettle", 1))
	check(await until(func() -> bool: return Game.level_id == &"kettle" and settled_now() and (Game.level as Kettle).settled, 40.0), "both are in the Kettle, visit %s" % Game.level.get(&"visit"))
	await meet("below")
	if host:
		check(Game.leads_back(&"heights", HERE), "the way up is open")
		Game.go_through(&"heights", HERE, THERE)
	check(await until(func() -> bool: return Game.level_id == &"heights" and settled_now(), 40.0) and not Game.looking.is_empty(), "both are up in the Heights again")
	me.invulnerable = true
	_toasts.clear()
	await meet("above")
	await wait(3.0)
	check(not level.finished and me.global_position.x > 78.0 and not _toasts.any(func(t: String) -> bool: return t.begins_with("Wait")), "they stand in the passage, and nobody is taken out: %s, %s" % [me.global_position, _toasts])
	check((level.get_node("Play/Gate") as HeightsGate).open and not (level.get_node("Play/Parade") as HeightsParade)._started and not Game.in_combat(), "the gate is open and nothing begins anew")
	var plate := level.get_node("Play/ToKettle") as WayBack
	await _by_hand(plate, Transform3D(me.global_basis, Vector3(50, 0.1, 0)), Vector3(82.6, 0.1, 0.4 if host else 1.0), func() -> bool: return Game.level_id == &"kettle")
	check(await until(func() -> bool: return Game.level_id == &"kettle" and settled_now(), 40.0) and Game.looking.is_empty(), "and both are down in the Kettle, where the story stands")
	# Neither leaves the game before the other has looked
	await meet("down")

func _hurt() -> void:
	me.invulnerable = false
	await until(func() -> bool: return me._shield <= 0.0)
	for i in 2:
		me.take_hit(Hit.make(80.0, &"melee", null, me.aim_point(), Vector3.BACK))
	await until(func() -> bool: return me.down, 2.0)

func _fall() -> void:
	await meet("before_fall")
	if host:
		await _hurt()
	check(await until(func() -> bool: return me.down if host else partner.down), "the host is down")
	await meet("fallen")

func _rise() -> void:
	await meet("before_rise")
	if host:
		Coop.people.stand_up()
		me.invulnerable = true
	check(await until(func() -> bool: return me.alive and partner.alive), "both are up")
	await meet("risen")

## Something the story does by itself, while the host is down: it must come after all, once they are up.
func _down_at_the_end(begin: Callable, came: Callable) -> void:
	await _fall()
	begin.call()
	await wait(17.0)
	check(not came.call(), "nothing goes on over somebody who is down")
	await _rise()
	check(await until(came, 20.0), "and once they are up, it does")

# ---- the model village -------------------------------------------------

## One drives, one has the levers, and for the last train they change places. Keys and eyes only, but for getting there.
func railway() -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	var room: RailwayPuzzle = level.find_children("*", "RailwayPuzzle", true, false)[0]
	var frame := room.frame
	if not check(frame != null and not frame.one, "the railway is laid out for two"):
		return
	await meet("in")
	_at_the_table(room, host)
	await wait(1.0)
	check(not room.piece("Send").enabled and not room.piece("Points_0").enabled and frame._go.enabled, "GO is there to be held, and the points have their levers")
	# Nobody at the levers: to the quarry, and home by itself.
	await _send_together(room, RailwayPuzzle.FISH, host, -1)
	check(room.sent.is_empty(), "with no hand on a lever the fish comes home again: %s" % [room.sent])
	for i in 3:
		var t: int = [RailwayPuzzle.FLOUR, RailwayPuzzle.BOOKS, RailwayPuzzle.FISH][i]
		var driving := host if i < 2 else not host
		await meet("train%d" % i)
		if i == 2:
			_at_the_table(room, driving)
			await wait(1.0)
		await _send_together(room, t, driving, RailwayPuzzle.HOME_OF[t])
		check(await until(func() -> bool: return room.sent.size() == i + 1 and room.sent[i] == [t, RailwayPuzzle.HOME_OF[t]]), "train %d has arrived: %s" % [t, room.sent])
		var theirs := await swap("agree%d" % i, {points = frame.points(), at = room.car(t, 0).position.snappedf(0.01)})
		if i < 2:
			check(theirs.points == frame.points() and theirs.at.distance_to(room.car(t, 0).position) < 0.03, "both see it there, with the points the same: %s, %s" % [frame.points(), theirs])
	check(await until(func() -> bool: return room.is_solved and bool(Game.flag(&"puzzle_railway")), 6.0), "the village has all it wants")
	check(await until(func() -> bool: return frame.one and not frame._covers[0].visible, 5.0), "and the canvas comes off")

func _at_the_table(room: RailwayPuzzle, driving: bool) -> void:
	_stand(room.to_global(Vector3(-1.9, 0.05, -2.9) if driving else Vector3(-0.8, 0.05, -8.6)))

## Hold on to it with the use key for as long as `on` says.
func _hold_on(h: Handle, on: bool) -> void:
	if on:
		face(h.use_point())
	if on != _pressing.get(h, false):
		if on and me.interact.target != h:
			return
		_pressing[h] = on
		key(KEY_E, on)

var _pressing := {}

## `to` is the end it should come to, -1 if nobody helps it there.
func _send_together(room: RailwayPuzzle, t: int, driving: bool, to: int) -> void:
	var frame := room.frame
	var name_ := "sent%d_%d" % [t, to]
	if driving:
		var wheel := room.piece("Turntable")
		for i in 6:
			if wheel.value == RailwayPuzzle.STALLS.find(t):
				break
			face(wheel.global_position)
			await until(func() -> bool: return me.interact.target == wheel, 2.0)
			await hold(KEY_E, 0.08)
			await wait(0.5)
		check(wheel.value == RailwayPuzzle.STALLS.find(t), "the turntable is at stall %d" % wheel.value)
	check(await until(func() -> bool: return room.at("Turntable") == RailwayPuzzle.STALLS.find(t), 12.0), "both see the turntable there")
	await meet(name_)
	var began := Time.get_ticks_msec()
	var set_off := false
	var stood := 0
	while Time.get_ticks_msec() - began < 60000:
		set_off = set_off or frame.train == t
		if set_off and frame.train < 0:
			break
		if driving:
			# Waits before the second points until the arrow over them shows the way.
			var stop := to >= 0 and frame.side >= 0 and frame.inner < 0 and frame.u > SignalFrame.TURN + 1.2 and frame.lies(1 + frame.side) != to % 2 \
				or to >= 0 and frame.side < 0 and frame.lies(0) != to / 2
			stood += int(stop)
			_hold_on(frame._go, not stop and not frame.home)
		elif to >= 0 and frame.inner < 0:
			var which := 0 if frame.side < 0 else 1 + frame.side
			var need: bool = int(frame.rest[which]) != (to / 2 if which == 0 else to % 2)
			var spot := room.to_global(Vector3(SignalFrame.LEVERS[which] + 0.25, 0.05, -8.6))
			if need and me.global_position.distance_to(spot) > 0.6:
				for h in frame._handles:
					_hold_on(h, false)
				await walk(spot, 0.4)
			_hold_on(frame._handles[which], need)
		await get_tree().process_frame
	for h: Handle in frame._handles + ([frame._go] as Array[Handle]):
		_hold_on(h, false)
	check(set_off and frame.train < 0, "the train has been out and come to rest (%.0f s, held back for %d frames)" % [(Time.get_ticks_msec() - began) / 1000.0, stood])
	await meet(name_ + "_over")
	await wait(0.4)

# ---- things to try for fun ---------------------------------------------

## What stands about in the Kettle and in Halden Heights, used by the guest while the host is elsewhere.
func pastimes() -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	await call("_pastimes_" + side.real)
	await meet("done with it")
	await compare("pastimes")

## Stand on the floor round it, where the game offers it.
func _go_to(thing: Node3D, off := 1.0) -> void:
	var at: Vector3 = thing.use_point()
	var map := me.get_world_3d().navigation_map
	for far: float in [off, off + 0.5, off + 1.0, off + 1.4]:
		for i in 12:
			var want := at + Vector3(sin(i * TAU / 12.0), 0, cos(i * TAU / 12.0)) * far
			var spot := NavigationServer3D.map_get_closest_point(map, want + Vector3.DOWN)
			if Vector2(spot.x - want.x, spot.z - want.z).length() > 0.3 or absf(spot.y - at.y + 1.0) > 1.0:
				continue
			_stand(spot + Vector3.UP * 0.05)
			await wait(0.1)
			face(at)
			await wait(0.12)
			if me.interact.target == thing:
				return

func _guest_uses(thing: Node3D, off := 1.0) -> void:
	if not host:
		await _go_to(thing, off)
		await press(thing)

func _pastimes_kettle() -> void:
	var kettle := level as Kettle
	if host:
		_stand(kettle.find_child("StopDoor", true, false).spawn_transform().origin)
		Game.set_flag(&"keep_darts")
		Game.set_flag(&"keep_sourdough")
		Game.set_flag(&"keep_record")
	check(await until(func() -> bool: return People.kept(&"record")), "both have brought the record")
	# The bell
	var lamb := People.find(get_tree(), &"lamb")
	await _guest_uses(level.find_children("*", "DeskBell", true, false)[0])
	check(await until(func() -> bool: return lamb._gesture > 0.0), "the guest rings, and Mr Lamb waves on both machines")
	await meet("rung")
	# The jukebox
	await _guest_uses(kettle.jukebox)
	check(await until(func() -> bool: return kettle.jukebox.index == 0), "the guest puts a record on for both: %d" % kettle.jukebox.index)
	await meet("played")
	# A word with somebody
	var olwen := People.find(get_tree(), &"olwen")
	await _guest_uses(olwen.talk_point, 1.3)
	check(await until(func() -> bool: return olwen.speaking() or Chat.busy() and Chat.current.speaker != null), "the guest speaks to her, and both hear it")
	check(await until(func() -> bool: return Story._captions._text.text.length() > 5), "and can read it: '%s'" % Story._captions._text.text)
	await meet("spoken")
	if host:
		check(not me.view.camera.current or me.controlled, "the host may still walk about")
	else:
		_stand(kettle.find_child("StopStaff", true, false).spawn_transform().origin)
	check(await until(func() -> bool: return not Chat.busy(), 6.0), "and it ends when the guest walks off")
	await meet("left her")
	# Darts, each on their own machine
	var darts: Darts = level.find_children("*", "Darts", true, false)[0]
	if not host:
		await _guest_uses(darts, 2.0)
		check(await until(func() -> bool: return TableGame.current == darts and not me.controlled), "the guest plays darts")
	await meet("playing")
	check(me.controlled == host and TableGame.playing() != host, "and nobody else's screen is taken")
	if not host:
		Scores.post(&"darts", 66)
		Scores.post(&"darts", 999)
		await wait(0.8)
		darts.leave(true)
	check(await until(func() -> bool: return Scores.best(&"darts") == 66), "the score is on the board for both: %d" % Scores.best(&"darts"))
	await meet("thrown")
	# Everybody chooses for themselves
	var had := Game.loadout.injectors
	var toast := _plate("toast")
	await meet("hungry")
	await _guest_uses(toast)
	if host:
		check(await until(func() -> bool: return Coop.people.theirs.injectors == had + 1), "the host has noted the guest's toast: %d" % Coop.people.theirs.injectors)
		await wait(1.5)
		check(Game.loadout.injectors == had and toast.visible and toast.can_use(me), "and may still choose for themselves")
	else:
		check(await until(func() -> bool: return Game.loadout.injectors == had + 1), "the guest has toast: %d after %d" % [Game.loadout.injectors, had])
		check(await until(func() -> bool: return not toast.visible, 4.0), "and has chosen")
	await meet("eaten")
	# The pipes
	if host:
		Game.set_flag(Kettle.SCRATCH)
		kettle.scratch()
	check(await until(func() -> bool: return kettle._listening and olwen.startled), "everybody listens at once")
	await until(func() -> bool: return not kettle._listening, 16.0)

## The host at the measuring door and the guest at the dominoes: both want Mr Lamb.
func measure() -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	var door: MeasureDoor = level.find_children("*", "MeasureDoor", true, false)[0]
	var table: DominoTable = level.find_children("*", "DominoTable", true, false)[0]
	var lamb := People.find(get_tree(), &"lamb")
	var tully := People.find(get_tree(), &"tully")
	_stand(door.to_global(Vector3(0, 0.05, -1.0)) if host else table.to_global(Vector3(-1.4, -0.7, -1.0)))
	await wait(0.5)
	# The guest plays all the while; the host leaves early
	if not host:
		table._use(me)
	await meet("seated")
	if host:
		door._use(me)
	check(await until(func() -> bool: return lamb.position.distance_to(door.stand) < 0.3, 12.0), "he comes to measure")
	await meet("beside")
	if host:
		door.leave(true)
	check(await until(func() -> bool: return lamb.position.distance_to(lamb.home) < 0.1 and not lamb.strolling, 12.0), "and goes back")
	check(lamb.pastime == ("work" if host else "listen"), "no stamping among the guest's tiles: %s" % lamb.pastime)
	await meet("back")
	if not host:
		table.leave(true)
	await wait(0.5)
	check(lamb.pastime == "work", "and after the game he stamps: %s" % lamb.pastime)
	await meet("again")
	# The guest gets up while he is at the door; the host hurries every line
	if not host:
		table._use(me)
	await meet("seated again")
	if host:
		door._use(me)
		_hurry_along(door)
	await until(func() -> bool: return lamb.position.distance_to(door.stand) < 0.3, 12.0)
	if not host:
		table.leave(true)
	await wait(0.3)
	check(lamb.pastime == "listen", "he does not stamp at the door: %s" % lamb.pastime)
	check(await until(func() -> bool: return not tully.strolling and tully.body._player.current_animation == "more/foot", 30.0), "Tully shows his foot, and stands still for it")
	check(await until(func() -> bool: return not lamb.strolling and lamb.position.distance_to(lamb.home) < 0.1 and Game.flag(&"measured_k1"), 25.0), "it is written down, and Mr Lamb is back")
	check(lamb.pastime == "work", "and stamps: %s" % lamb.pastime)
	await meet("measured")

func _hurry_along(door: MeasureDoor) -> void:
	while TableGame.current == door:
		if door._talking:
			Coop.ask(door, &"next")
		await wait(0.3)

func _plate(what: String) -> Meal:
	return get_tree().get_nodes_in_group(&"meal").filter(func(m: Meal) -> bool: return m.meal == what and m.is_visible_in_tree())[0]

## A meal and a measuring for each of the two: the guest first, the host first, and both at once. In the first two the guest
## goes away in between and comes back.
func each() -> void:
	if not await _in_there():
		return
	for turn: Array in [["guest", "toast", "toast"], ["host", "soup", "tea"], ["", "soup", "soup"]]:
		var first: String = turn[0]
		print("-- %s" % (first + " first" if first else "both at once"))
		await _new_visit(first)
		if first == "guest":
			# The one from the last toast is still in the other pocket
			if host:
				check(await until(func() -> bool: return Coop.people.theirs.injectors == Loadout.MAX_INJECTORS + 1), "the host knows about the last toast")
			else:
				Game.loadout.injectors = Loadout.MAX_INJECTORS + 1
		var had := Game.loadout.injectors
		await meet("hungry " + first)
		if first:
			if side.who == first:
				await _have(turn[1], had)
				await _be_measured()
			await meet("first " + first)
			await _so_far(first == "host", first == "guest", first)
			if side.who != first:
				check(_plate(turn[2]).can_use(me), "the table is still laid for the other")
			if host:
				var kept: Dictionary = SaveFile.read().flags
				check(kept.has("ate_k1") == (first == "host") and kept.has("ate_k1_moss") == (first == "guest"), "and that is what is saved")
			await _away_and_back(first)
			await _so_far(first == "host", first == "guest", first + " again")
			if not host:
				check(Game.loadout.injectors == had + int(first == "guest" and turn[1] == "toast"), "what they have eaten is still theirs: %d after %d" % [Game.loadout.injectors, had])
			await meet("second " + first)
			had = Game.loadout.injectors
			if side.who != first:
				await _have(turn[2], had)
				await _be_measured()
			else:
				check(get_tree().get_nodes_in_group(&"meal").all(func(m: Meal) -> bool: return not m.can_use(me)), "nobody eats twice")
				check(not _measuring_door().can_use(me), "or is measured twice")
		else:
			await _go_to(_plate("soup"))
			await meet("spoons")
			await _have("soup", had, false)
			var door := _measuring_door()
			_stand(door.to_global(Vector3(0.35 if host else -0.35, 0.05, -1.1)))
			await meet("backs")
			await wait(1.0)
			door._use(me)
			await wait(1.5)
			var other := await swap("at the door", {there = TableGame.current == door})
			check((TableGame.current == door) != bool(other.there), "one of them stands there")
			if TableGame.current == door:
				await _hurry_along(door)
			else:
				await until(func() -> bool: return not door._on, 60.0)
				await _be_measured()
		await meet("done " + first)
		await _so_far(true, true, first + " both")
		var ate := [turn[1], turn[2]] if first != "guest" else [turn[2], turn[1]]
		check([Meals.eaten(0), Meals.eaten(1)] == [StringName(ate[0]), StringName(ate[1])], "each has what they chose: %s, %s" % [Meals.eaten(0), Meals.eaten(1)])
		await compare("both " + first)
	if host:
		# As on a later visit, when Marlow was not measured on the first
		var door := _measuring_door()
		level.chatter_stage = &"k2"
		Game.flags.erase("measured_marlow")
		check(await until(func() -> bool: return door._wanted(me), 20.0) and not door._wanted(Coop.people.partner), "Moss does not take Marlow's turn on the next visit")
		Game.flags["measured_marlow"] = true
		check(door._wanted(Coop.people.partner), "and with a mark for each the words are for whoever asks")
	await meet("next visit")

func _measuring_door() -> MeasureDoor:
	return level.find_children("*", "MeasureDoor", true, false)[0]

## As on arrival, for both.
func _new_visit(name_: String) -> void:
	await meet("visit " + name_)
	var was: int = Coop.tale.epoch
	if host:
		for id: String in Game.flags.keys():
			if id.begins_with("ate_k") or id.begins_with("meal") or id.begins_with("measured_"):
				Game.flags.erase(id)
		Game.flags[String(Kettle.SCRATCH)] = true
		Game.flags.keep_sourdough = true
		Game.measured.clear()
		Game.enter_level(Game.level_id)
	check(await until(func() -> bool: return Coop.tale.epoch == was + 1 and settled_now(), 60.0), "both arrive")
	await sit_through()
	me.invulnerable = true

func _have(what: String, had: int, walk_ := true) -> void:
	var plate := _plate(what)
	if walk_:
		await _go_to(plate)
	await press(plate)
	check(await until(func() -> bool: return Meals.eaten(0 if host else 1) == StringName(what)), "the %s has %s" % [side.who, what])
	check(await until(func() -> bool: return not plate.visible, 4.0), "and their table is cleared")
	check(Game.loadout.injectors == had + int(what == "toast"), "with what it is good for: %d after %d" % [Game.loadout.injectors, had])

func _be_measured() -> void:
	var door := _measuring_door()
	_stand(door.to_global(Vector3(0, 0.05, -1.0)))
	check(await until(func() -> bool: return door.can_use(me), 20.0), "Mr Lamb has time for the %s" % side.who)
	await press(door)
	if check(await until(func() -> bool: return TableGame.current == door), "the %s stands there" % side.who):
		await _hurry_along(door)

## Marks and register, on this machine.
func _so_far(marlow: bool, moss: bool, name_: String) -> void:
	await until(func() -> bool: return ("marlow" in Game.measured_so_far()) == marlow and ("moss" in Game.measured_so_far()) == moss)
	var marks := [&"measured_marlow", &"measured_moss"].map(func(g: StringName) -> bool: return get_tree().get_nodes_in_group(g).any(func(n: Node) -> bool: return n is Node3D and n.is_visible_in_tree()))
	check(marks == [marlow, moss], "%s: the marks on the door are Marlow's %s, Moss's %s" % [name_, marks[0], marks[1]])
	check(["marlow" in Game.measured_so_far(), "moss" in Game.measured_so_far()] == [marlow, moss], "%s: and so is the register: %s" % [name_, Game.measured_so_far()])

## The guest leaves the game, and joins again.
func _away_and_back(name_: String) -> void:
	await meet("going " + name_)
	var with: int = Coop.link.other
	if host:
		check(await until(func() -> bool: return not Coop.together(), CoopLink.SILENCE + 6.0), "the host is alone")
		await meet("gone " + name_)
	else:
		Coop.leave()
		Game.to_title()
		check(await until(func() -> bool: return Game.level == null and not Game.is_busy(), 10.0), "the guest has gone")
		await meet("gone " + name_)
		await wait(0.5)
		check(Coop.join("127.0.0.1:%d" % side.port) == "", "and asks to join again")
	check(await until(func() -> bool: return Coop.link.other not in [0, with] and settled_now() if host else settled_now() and level != null, 60.0), "both are here again")
	await sit_through()
	me.invulnerable = true
	await meet("here " + name_)

func _pastimes_heights() -> void:
	if host:
		Game.set_flag(&"heights_seen_sea")
		_stand(Vector3(28, 0.1, 0.6))
	await meet("host away")
	# The gallery
	var stall: HeightsGallery = level.get_node("Play/GalleryGame")
	var rivets := int(Game.loadout.reserve.get(&"rivets", 0))
	if not host:
		_stand(Vector3(32, 0.65, 27.2))
		await wait(0.4)
		await press(stall)
	check(await until(func() -> bool: return stall.playing), "the guest starts the gallery for both")
	check(await until(func() -> bool: return stall._lent == not host), "with the house's rivets for whoever stands there")
	if not host:
		await _shoot_a_duck(stall)
	check(await until(func() -> bool: return stall.points > 0, 12.0), "a duck falls and counts: %d" % stall.points)
	await wait(0.6)
	var theirs := await swap("points", {points = stall.points})
	check(theirs.points == stall.points, "the card says the same on both: %d, %d" % [stall.points, theirs.points])
	if not host:
		_stand(Vector3(18, 0.65, 18))
	check(await until(func() -> bool: return not stall.playing), "it ends when nobody is there")
	await wait(0.3)
	check(int(Game.loadout.reserve.get(&"rivets", 0)) == rivets, "and everybody has their own rivets again: %d, %d before" % [int(Game.loadout.reserve.get(&"rivets", 0)), rivets])
	await meet("shot")
	# The wheel
	var wheel: HeightsWheel = level.get_node("Play/Wheel")
	if not host:
		_stand(Vector3(-36, 0.1, 7.2))
		await wait(0.4)
		await press(wheel._lever)
	check(await until(func() -> bool: return wheel.holding and wheel._hum != null), "the guest pulls the lever and hears the organ")
	var car := wheel._cars[0]
	var was := car.position
	check(await until(func() -> bool: return car.position.distance_to(was) > 0.4, 12.0), "the wheel turns on both, though the host is far away")
	if host:
		wheel.angle = PI - 0.04
	check(await until(func() -> bool: return wheel.free, 14.0), "he is down, and it runs by itself")
	await meet("down")
	if host:
		for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
			if zone.running:
				for e in get_tree().get_nodes_in_group(&"enemy"):
					if e.alive:
						e.take_hit(Hit.make(9999.0, &"blast", me, e.global_position, Vector3.UP))
	await wait(1.0)
	var low := 0
	for i in wheel._cars.size():
		if wheel._cars[i].position.y < wheel._cars[low].position.y:
			low = i
	var cars := await swap("car", {i = low})
	low = low if host else int(cars.i)
	await _ride(wheel._cars[low], Vector3(0.35, 0.05 - HeightsWheel.HANG, 0.0), "the wheel", 12.0)
	# The swans
	var swans: HeightsSwans = level.get_node("Play/Swans") if level.has_node("Play/Swans") else get_tree().get_first_node_in_group(&"heights_swans")
	await _ride(swans._boats[2], Vector3(0.35, 0.05, 0.1), "a swan", 8.0)
	# A token
	if host:
		Game.set_flag(&"heights_arcade_done")
		_stand(Vector3(28, 0.1, 0.6))
	var token := level.get_node("Play/TokenArcade") as HeightsToken
	await until(func() -> bool: return token.visible)
	var coin := token.get_instance_id()
	await _guest_uses(token)
	check(await until(func() -> bool: return not is_instance_id_valid(coin)), "the guest takes a token, and it is gone for both")
	await meet("token")
	# The ponies
	var ponies: HeightsMachine = get_tree().get_nodes_in_group(&"heights_machine").filter(func(m: HeightsMachine) -> bool: return m.what == "ponies")[0]
	await _guest_uses(ponies)
	check(await until(func() -> bool: return ponies.going > 0.0), "the ponies start on both")
	if not host:
		me.place(Transform3D(Basis(), ponies.centre + Vector3(3.0, 0.4, 0.0)))
	check(host or await until(func() -> bool: return me.velocity.length() > 6.0, 5.0), "and throw the guest off")
	await meet("thrown off")
	# What the host's script does
	if host:
		Game.set_flag(&"heights_lights_out")
		stall.halt()
	check(await until(func() -> bool: return stall.stopped), "the ducks stand still for both")

## The five in Halden Heights that take the view or the controls of whoever uses them. The other one keeps their own and walks.
func toys() -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	if host:
		Game.set_flag(&"heights_seen_sea")
	me.arsenal.select(&"spanner")
	await _toys_golf()
	await _toys_looking()
	await _toys_strength()
	await _toys_lies()
	await meet("done with it")
	await compare("toys")

## The guest does `what`; the host walks up and down between two places until it is over, and must have legs and eyes all the
## time. `watch` runs on both in every frame, with a dictionary to put down what was seen.
func _meanwhile(name_: String, from: Vector3, to: Vector3, what: Callable, watch := Callable()) -> Dictionary:
	if host:
		_stand(from)
	await meet(name_)
	var seen := {robbed = 0, way = 0.0, last = me.global_position}
	var look := func() -> void:
		if host:
			seen.robbed += int(not me.controlled or not me.view.camera.current or not me.view.hands.visible)
			seen.way += me.global_position.distance_to(seen.last)
			seen.last = me.global_position
		if watch.is_valid():
			watch.call(seen)
	get_tree().process_frame.connect(look)
	var over: String = side.folder.path_join(name_ + ".over")
	if host:
		var turn := 0
		while not FileAccess.file_exists(over) and turn < 60:
			turn += 1
			await walk(to if turn % 2 else from, 0.6, 6.0)
	else:
		await what.call()
		await wait(0.3)
		FileAccess.open(over, FileAccess.WRITE).store_string("x")
	get_tree().process_frame.disconnect(look)
	if host:
		check(seen.robbed == 0 and seen.way > 3.0, "%s: the host walks %.0f m meanwhile and keeps view and controls (%d frames without)" % [name_, seen.way, seen.robbed])
	else:
		check(me.controlled and me.view.camera.current and me.view.hands.visible, "%s: and the guest has theirs again" % name_)
	await meet(name_ + " over")
	return seen

## The spanner as a putter, with the mouse button, until the ball is in or eight are used up.
func _putt_out(course: HeightsGolf) -> void:
	var hole := course.hole
	while course.playing and course.hole == hole and not course.done[hole]:
		if course.rolling or not course._armed:
			await get_tree().process_frame
			continue
		var h: Dictionary = course.holes[hole]
		var far := course.pos.distance_to(Vector2(h.cup[0], h.cup[1]))
		var want := pow(clampf((sqrt(2.0 * 1.1 * far) + 0.1) / HeightsGolf.FULL, 0.02, 1.0), 0.8)
		click(true)
		await until(func() -> bool: return course.power >= want, 3.0)
		click(false)
		await until(func() -> bool: return course.rolling, 2.0)
	await until(func() -> bool: return not course.playing, 4.0)

func _tee_off(course: HeightsGolf, i: int) -> void:
	var tee := course._tees[i]
	_stand(tee.global_position + Vector3(0.0, -0.1, 0.9))
	await wait(0.4)
	await press(tee)

func _toys_golf() -> void:
	var course: HeightsGolf = level.get_node("Play/Course")
	var ball := course._balls[0]
	var start := ball.position
	var seen := await _meanwhile("golf", Vector3(20, 0.1, 0.6), Vector3(26, 0.1, 0.6), func() -> void:
		await _tee_off(course, 0)
		check(await until(func() -> bool: return course.playing and course._camera.current and not me.controlled, 3.0), "the guest stands at hole one, on their own screen")
		# A menu, and back to the ball
		level.hud._stop_for_player()
		await wait(0.4)
		(level.hud._open as Screen).close()
		await wait(0.4)
		check(course.playing and not me.controlled and course._camera.current and course.strokes[0] == 0, "a menu in between changes nothing")
		await wait(0.4)
		await _putt_out(course)
		check(course.done[0], "the guest plays it out in %d" % course.strokes[0]),
	func(s: Dictionary) -> void:
		s.far = maxf(s.get("far", 0.0), ball.position.distance_to(start))
		s.closed = s.get("closed", false) or course._theirs == 0 and not course._tees[0].enabled
		s.leaps = maxf(s.get("leaps", 0.0), ball.position.distance_to(s.get("ball", ball.position)))
		s.ball = ball.position)
	check(seen.far > 4.0 and seen.leaps < 1.6, "the ball rolls %.1f m here, %.2f at most in one frame" % [seen.far, seen.leaps])
	if host:
		check(seen.closed and not course.playing, "and the hole was the guest's alone")
	check(await until(func() -> bool: return course.done[0] and Game.flag(&"score_golf") == course.strokes[0]), "hole one is on the card: %s, %s" % [course.strokes, Game.flag(&"score_golf")])
	# Two at once, each at a hole of their own
	await meet("two holes")
	await _tee_off(course, 3 if host else 1)
	check(await until(func() -> bool: return course.playing and course.hole == (3 if host else 1) and course._theirs == (1 if host else 3)), "each stands at their own hole")
	await meet("both there")
	await _putt_out(course)
	check(await until(func() -> bool: return course.played() == 3, 60.0), "three holes are done: %s" % [course.done])
	await wait(0.6)
	var theirs := await swap("card", {strokes = course.strokes, clock = course.clock - Coop.clock(), balls = course._balls.map(func(b: Node3D) -> Vector3: return b.position)})
	check(theirs.strokes == course.strokes and Game.flag(&"score_golf") == course.total(), "one card for both: %s, %d" % [course.strokes, course.total()])
	check(absf(theirs.clock) < 0.05 and absf(course.clock - Coop.clock()) < 0.05, "and one clock for mill and cloud")
	for i in course._balls.size():
		if theirs.balls[i].distance_to(course._balls[i].position) > 0.12:
			check(false, "ball %d lies at %s here and %s there" % [i + 1, course._balls[i].position, theirs.balls[i]])
	# The shaft that swallows the ball and gives it back, and the water, which costs a stroke; then the guest walks off
	var pipe := course._balls[5]
	var wet := course._balls[7]
	seen = await _meanwhile("shaft and water", Vector3(20, 0.1, 0.6), Vector3(26, 0.1, 0.6), func() -> void:
		await _tee_off(course, 5)
		await wait(0.3)
		await _putt_out(course)
		await _tee_off(course, 7)
		await until(func() -> bool: return course._armed, 3.0)
		course.aim = atan2(1.4, 3.2)
		click(true)
		await until(func() -> bool: return course.power >= 0.5, 3.0)
		click(false)
		await until(func() -> bool: return course.rolling, 2.0)
		await until(func() -> bool: return not course.rolling and course._armed, 12.0)
		await hold(KEY_E, 0.1),
	func(s: Dictionary) -> void:
		s.gone = s.get("gone", false) or not pipe.visible
		s.out = maxf(s.get("out", 0.0), wet.position.distance_to(Vector3(36, wet.position.y, -22.3))))
	theirs = await swap("deep", {strokes = course.strokes, pipe = pipe.position, wet = wet.position, done = course.done})
	check(seen.gone and pipe.visible and course.done[5], "the ball goes down the shaft and comes out again, in %d" % course.strokes[5])
	check(seen.out > 1.0 and course.strokes[7] == 2, "the water costs one more: %d (%.1f m out)" % [course.strokes[7], seen.out])
	check(theirs.strokes == course.strokes and theirs.done == course.done and theirs.pipe.distance_to(pipe.position) < 0.12 and theirs.wet.distance_to(wet.position) < 0.12, "and both see the same afterwards: %s" % [course.strokes])
	check(await until(func() -> bool: return course._theirs < 0 and course._tees[7].enabled), "the hole is free for either")
	await meet("dry")
	# Both reach for the same tee, and whoever gets it goes away again
	var tee := course._tees[2]
	_stand(tee.global_position + Vector3(-0.35 if host else 0.35, -0.1, 0.9))
	await wait(0.4)
	face(tee.use_point())
	await meet("same tee")
	await hold(KEY_E, 0.12)
	await wait(0.8 + Coop.link.round_trip * 2.0)
	var who := await swap("same", {playing = course.playing})
	check(course.playing != who.playing and not tee.enabled, "of two at one tee only one plays (this one: %s)" % course.playing)
	if course.playing:
		await hold(KEY_E, 0.1)
	check(await until(func() -> bool: return not course.playing and course._theirs < 0 and tee.enabled and me.controlled), "and the hole is open again")
	await meet("golf left")

func _toys_looking() -> void:
	var scope: HeightsToy = level.get_node("Play/Telescope")
	var photo: HeightsToy = level.get_node("Play/PhotoBoard")
	var slide: HeightsToy = level.get_node("Play/Slide")
	var wheel: HeightsWheel = level.get_node("Play/Wheel")
	var said := []
	var hear := func(text: String, _icon: StringName) -> void: said.append(text)
	Game.toast.connect(hear)
	var seen := await _meanwhile("telescope", Vector3(20, 0.1, 0.6), Vector3(26, 0.1, 0.6), func() -> void:
		await _go_to(scope)
		await press(scope)
		check(await until(func() -> bool: return is_instance_valid(scope._camera) and scope._camera.current and not me.controlled, 3.0), "the guest looks through the telescope")
		await wait(1.5)
		await hold(KEY_E, 0.1),
	func(s: Dictionary) -> void: s.wave = maxf(s.get("wave", 0.0), wheel._dobbs._wave))
	check(seen.wave > 8.0, "and Mr Dobbs waves on both: %.1f s" % seen.wave)
	said.clear()
	seen = await _meanwhile("photograph", Vector3(-4, 0.1, 0.6), Vector3(-10, 0.1, 0.6), func() -> void:
		await _go_to(photo)
		await press(photo)
		await wait(1.5),
	func(s: Dictionary) -> void: s.flash = maxf(s.get("flash", 0.0), photo._flash.light_energy))
	check(seen.flash > 5.0, "the flash is seen by both: %.1f" % seen.flash)
	check(said.size() == int(not host), "and only the one in the picture is told about it: %s" % [said])
	Game.toast.disconnect(hear)
	var top := slide.use_point()
	seen = await _meanwhile("slide", Vector3(44, 0.1, 0.6), Vector3(50, 0.1, 0.6), func() -> void:
		await _go_to(slide)
		await press(slide)
		check(slide._run >= 0.0 and not me.controlled, "the guest rides the slide")
		await until(func() -> bool: return slide._run < 0.0, 20.0)
		await wait(0.6),
	func(s: Dictionary) -> void:
		var rider: Player = partner if host else me
		s.up = s.get("up", false) or rider.global_position.distance_to(top) < 3.0
		s.path = s.get("path", 0) + int(slide._curve.get_closest_point(rider.global_position).distance_to(rider.global_position) < 0.7)
		s.low = rider.global_position.y)
	check(seen.up and seen.low < 1.5 and seen.path > 30, "and is seen to go down it: %s" % [seen])
	# Both at once, one behind the other
	await meet("both slide")
	if not host:
		await wait(0.7)
	await _go_to(slide)
	await press(slide)
	check(slide._run >= 0.0 and not me.controlled, "both ride")
	check(await until(func() -> bool: return slide._run < 0.0 and me.controlled, 20.0) and me.global_position.y < 1.5, "and both arrive")
	await meet("slid")

func _toys_strength() -> void:
	var game: HeightsStrength = level.get_node("Play/Strength")
	var spots := [Vector3(46, 0.1, 0.6), Vector3(51, 0.1, 0.6)]
	# In the pocket, or still lying there
	var amber := func() -> int:
		return Game.loadout.amber + level.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Pickup and n.kind == &"amber" and n.global_position.distance_to(game.global_position) < 5.0).size()
	var before: int = amber.call()
	var strike := func(least: float) -> void:
		await until(func() -> bool: return game.playing and game._armed, 3.0)
		await until(func() -> bool: return pow(0.5 - 0.5 * cos(game._sweep * 3.6), 0.8) > least, 4.0)
		click(true)
		await wait(0.1)
		click(false)
		await until(func() -> bool: return not game._mine, 8.0)
	var watch := func(s: Dictionary) -> void:
		s.high = maxf(s.get("high", 0.0), game._height)
		if game._card.visible and not game._up and game._goal > 0.0 and game._height > game._goal - 0.02:
			s.card = game._card._score.text
		s.kept = s.get("kept", false) or host and game._theirs and not game.can_use(me)
	var seen := await _meanwhile("strength", spots[0], spots[1], func() -> void:
		await _go_to(game, 1.3)
		await press(game)
		check(await until(func() -> bool: return game.playing and not me.controlled, 3.0), "the guest tries their strength")
		await strike.call(0.35), watch)
	var theirs := await swap("score", {high = seen.high, card = seen.get("card", "")})
	check(seen.high > 0.3 and absf(theirs.high - seen.high) < 0.03, "the puck goes up on both: %.2f, %.2f" % [seen.high, theirs.high])
	check(seen.get("card", "") != "" and theirs.card == seen.card, "and both read the score: '%s', '%s'" % [seen.get("card", ""), theirs.card])
	check(int(Game.flag(&"score_strength")) == roundi(game._goal * 100.0), "which is on the board: %s" % Game.flag(&"score_strength"))
	if host:
		check(seen.kept, "and nobody else can use it meanwhile")
	# Two foremen: first the guest plays and the host swings along, then the other way about
	for turn in 2:
		var plays := host == (turn == 1)
		var plate := game.to_global(game.foot)
		check(await until(func() -> bool: return game._height < 0.02 and not game._theirs, 6.0), "it is free again")
		_stand(Vector3(game.global_position.x + (-0.5 if plays else 1.0), 0.1, game.global_position.z + (1.2 if plays else 0.6)))
		await wait(0.4)
		await meet("plate%d" % turn)
		if plays:
			await press(game)
			await strike.call(0.35)
		else:
			me.arsenal.select(&"spanner")
			face(plate)
			await until(func() -> bool: return partner.flags & CoopPartner.SWING != 0, 12.0)
			click(true)
			await wait(0.1)
			click(false)
			await until(func() -> bool: return game._two, 3.0)
		check(await until(func() -> bool: return game._two and game._card._score.text.contains("Two foremen"), 5.0), "two spanners ring the bell: '%s', %.2f" % [game._card._score.text, game._goal])
		check(await until(func() -> bool: return bool(Game.flag(&"heights_bell")) and me.controlled, 5.0), "the bell is noted, and both have their legs")
		await meet("rung%d" % turn)
	await wait(0.6)
	check(amber.call() - before == 1, "one piece of amber falls, not one for each: %d" % (amber.call() - before))

## Things the guest's machine has no right to say.
func _toys_lies() -> void:
	await meet("lies")
	var course: HeightsGolf = level.get_node("Play/Course")
	var game: HeightsStrength = level.get_node("Play/Strength")
	var was := [course.strokes.duplicate(), course.done.duplicate(), Game.flag(&"score_strength"), Game.flag(&"score_golf")]
	await until(func() -> bool: return game._height < 0.02, 6.0)
	if not host:
		_stand(Vector3(28, 0.1, 0.6))
		await wait(0.5)
		for value: Variant in [99, -7, 5, "x", null, [], 1.5, {}]:
			Coop.ask(course, &"tee", value)
			Coop.ask(game, &"take", value)
			Coop.ask(game, &"hit", value)
			Coop.ask(course, &"ball", value)
		for value: Variant in [[5, &"in", Vector2(21.8, -22)], [5, &"putt", Vector2(1e6, 0)], [99, &"putt", Vector2.ZERO], ["a", 1, 2], [5, "putt", 3]]:
			Coop.ask(course, &"card", value)
		Coop.ask(game, &"hit", 1.0)
	await wait(1.0 + Coop.link.round_trip)
	check(was == [course.strokes, course.done, Game.flag(&"score_strength"), Game.flag(&"score_golf")] and course._theirs < 0 and not game._up and not game._theirs, "nothing comes of what is not true")

## Both choose on the weapon wheel with the left stick, each another weapon, and nobody walks with it.
func wheel() -> void:
	if not await _in_there(Arsenal.SLOTS):
		return
	me.invulnerable = true
	_stand(Vector3(32.5 if host else 31.5, 0.65, 27.2))
	await wait(0.6)
	var ways: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	for turn in 4:
		var i := turn if host else (turn + 1) % 4
		me.arsenal.select(Arsenal.SLOTS[(i + 2) % 4])
		await wait(0.8)
		await meet("turn%d" % turn)
		var from := me.global_position
		_pad_y(true)
		check(await until(func() -> bool: return me.arsenal.wheel_open, 2.0) and Engine.time_scale == 1.0, "the wheel is open, at full speed")
		_pad_stick(ways[i])
		await wait(0.4)
		_pad_y(false)
		await wait(0.4)
		check(me.global_position.distance_to(from) < 0.02, "with the stick still over they stay where they are: %.2f m" % me.global_position.distance_to(from))
		_pad_stick(Vector2.ZERO)
		var theirs := Arsenal.SLOTS[(turn + 1) % 4 if host else turn]
		check(await until(func() -> bool: return me.arsenal.current == Arsenal.SLOTS[i] and partner.weapon == theirs, 3.0),
			"this one has %s, the other %s" % [me.arsenal.current, partner.weapon])
	await meet("chosen")
	await wait(0.2)
	var was := me.global_position
	_pad_stick(Vector2.DOWN)
	await wait(0.3)
	_pad_stick(Vector2.ZERO)
	check(me.global_position.distance_to(was) > 0.3, "and then the stick walks again")
	# On the run already, and Y held too long for a tap: the same weapon, and no stop
	for ticks: int in [12, 30]:
		_stand(Vector3(20, 0.1, 0.6 if host else 1.8))
		me.view.set_facing(-PI * 0.5)
		me.arsenal.select(&"rivet_gun")
		await wait(0.8)
		await meet("run%d" % ticks)
		_pad_stick(Vector2.UP)
		await wait(0.3)
		check(me.velocity.length() > 2.0, "on the run")
		var opened := [false]
		_pad_y(true)
		for i in ticks:
			await get_tree().physics_frame
			opened[0] = opened[0] or me.arsenal.wheel_open
		_pad_y(false)
		await wait(0.1)
		check(opened[0] and me.velocity.length() > 2.0, "Y held for %d ticks on the run: the wheel was open and they run on, %.1f m/s" % [ticks, me.velocity.length()])
		_pad_stick(Vector2.ZERO)
		await wait(0.6)
		check(me.arsenal.current == &"rivet_gun", "with %s in hand" % me.arsenal.current)
	Controls.pad_active = false
	await meet("wheel over")

func _pad_y(on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_Y
	e.pressed = on
	Input.parse_input_event(e)

func _pad_stick(way: Vector2) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = way.x if axis == JOY_AXIS_LEFT_X else way.y
		Input.parse_input_event(e)

## What two find who left Station Nine with the spanner only; and the third token, taken while one of them waits on the promenade.
func cue() -> void:
	if not await _in_there([&"spanner"]):
		return
	me.invulnerable = true
	if host:
		Game.set_flag(&"heights_seen_sea")
	var stall: HeightsGallery = level.get_node("Play/GalleryGame")
	_stand(Vector3(32.5 if host else 31.5, 0.65, 27.2))
	await wait(0.4)
	await meet("at the counter")
	check(not Game.loadout.has_weapon(&"rivet_gun") and not stall.can_use(me), "no gun, no gallery")
	if not host:
		await press(level.get_node("Play/GalleryGun"))
	check(await until(func() -> bool: return Game.loadout.has_weapon(&"rivet_gun") and level.get_node_or_null("Play/GalleryGun") == null), "the guest takes the gun on the counter, and both have one: %d, %d" % [me.arsenal.loaded(&"rivet_gun"), int(Game.loadout.reserve.rivets)])
	for turn in 6:
		await meet("round%d" % turn)
		me.arsenal.select(&"rivet_gun")
		if not host:
			await press(stall)
		check(await until(func() -> bool: return stall.playing and stall._lent), "both shoot")
		await _shoot_them(stall)
		await wait(0.3)
		if stall.points >= HeightsGallery.TARGET:
			break
		await wait(1.0)
	check(stall.points >= HeightsGallery.TARGET, "won with %d" % stall.points)
	var fight: EncounterZone = level.get_node("Play/FightArcade")
	var open := [false]
	await until(func() -> bool:
		open[0] = open[0] or stall.can_use(me)
		return fight.running, 10.0)
	check(fight.running and stall.stopped and not open[0], "neither can shoot again before the fight")
	await meet("fight")
	if host:
		fight._complete()
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive and e.is_hunting():
				e.take_hit(Hit.make(9999.0, &"blast", me, e.global_position, Vector3.UP))
		Game.set_flag(&"heights_arcade_done")
	check(await until(func() -> bool: return bool(Game.flag(&"heights_arcade_done")) and not Game.in_combat(), 12.0), "it is over")
	check(not stall.can_use(me), "and the gallery stays shut")
	# The third token
	var parade: HeightsParade = level.get_node("Play/Parade")
	if host:
		for flag: StringName in [&"heights_token_arcade", &"heights_token_lake", &"puzzle_railway"]:
			Game.set_flag(flag)
		_stand(Vector3(6, 0.1, -0.5))
	var token := level.get_node("Play/RailwayToken") as Interactable
	check(await until(func() -> bool: return token.can_use(me)), "the railway's token lies there")
	await wait(1.0)
	await meet("waiting")
	check(not parade.begun() and not parade.rolling, "no parade with two")
	await _guest_uses(token)
	check(await until(func() -> bool: return bool(Game.flag(&"heights_all_tokens"))), "the guest takes the third")
	check(await until(func() -> bool: return parade.rolling, 4.0), "and the parade comes, for the host who waits in its way")
	var mark := (level.get_node("Play/BearingParade") as ObjectiveMarker).active and not (level.get_node("Play/BearingOut") as ObjectiveMarker).active
	check(mark, "the way points to the promenade on both")
	await meet("cue over")
	await compare("cue")

## The three tokens are pointed out: the winner's view turns to each, the other's is let alone, and the other one takes it.
func tokens_host() -> void:
	await _tokens(true)

func tokens_guest() -> void:
	await _tokens(false)

func _tokens(by_host: bool) -> void:
	if not await _in_there():
		return
	me.invulnerable = true
	var won := host == by_host
	var who: Player = me if won else Coop.partner_of(me)
	if host:
		Game.set_flag(&"heights_seen_sea")
	for title: String in ["TokenArcade", "RailwayToken", "TokenLake"]:
		var token: HeightsToken = level.get_node("Play/" + title)
		var from: Array = {TokenArcade = [Vector3(14, 0.65, 39.6), Vector3(17, 0.65, 40.0)], RailwayToken = [Vector3(25.0, 0.65, -19.0), Vector3(28.0, 0.65, -18.5)],
			TokenLake = [Vector3(-37.5, 0.25, 35.0), Vector3(-31.5, 0.25, 35.5)]}[title]
		var spot: Vector3 = from[0 if won else 1]
		var turned := [false, 0.0]
		check(not token.known() and not token.cue.visible, title + ": nothing is said of it before")
		await meet(title)
		match title:
			"TokenArcade":
				_away_from(token, spot)
				await meet("fight")
				var fight: EncounterZone = level.get_node("Play/FightArcade")
				if host:
					fight.start()
					await until(func() -> bool:
						for e: Enemy in fight._alive.duplicate():
							if is_instance_valid(e) and e.alive and e.damaged.is_connected(token._on_hit):
								e.take_hit(Hit.make(9999.0, &"blast", who, e.global_position, Vector3.UP))
						return fight.done, 60.0)
					check(fight.done and token._hand == who, "the fight is won by the %s" % ("host" if by_host else "guest"))
			"RailwayToken":
				var room: RailwayPuzzle = level.find_children("*", "RailwayPuzzle", true, false)[0]
				if won:
					_at_the_table(room, true)
					await wait(1.0)
					face(room.frame._go.use_point())
					await until(func() -> bool: return me.interact.target == room.frame._go, 2.0)
					await hold(KEY_E, 0.6)
				await meet("go")
				if host:
					check(token._hand == who, "it knows who held GO")
				_away_from(token, spot)
				await wait(0.5)
				await meet("solved")
				if host:
					Game.set_flag(&"puzzle_railway")
			"TokenLake":
				if host:
					(level.get_node("Play/FightLove/Stalker0") as Enemy).take_hit(Hit.make(9999.0, &"blast", me, me.global_position, Vector3.UP))
				await until(func() -> bool: return not Game.in_combat(), 5.0)
				await meet("quiet")
				if not won:
					# The second on the island
					await until(func() -> bool: return bool(Game.flag(HeightsToken.LAKE)), 8.0)
				_away_from(token, spot)
		check(await until(func() -> bool: return token.known(), 40.0), title + ": it is out")
		var yaw := me.view.yaw
		var began := Time.get_ticks_msec()
		var words := false
		while Time.get_ticks_msec() - began < 9000:
			await get_tree().process_frame
			turned[0] = turned[0] or token.cue._turning
			turned[1] = maxf(turned[1], absf(wrapf(me.view.yaw - yaw, -PI, PI)))
			words = words or token.cue.visible and token.cue._words.modulate.a > 0.5
		var off := rad_to_deg(me.view.forward().angle_to(token.global_position - me.view.aim_origin()))
		if won:
			check(turned[0] and off < 4.0, "%s: the winner's view turns to it, %.0f degrees, and is %.1f off" % [title, rad_to_deg(turned[1]), off])
		else:
			check(not turned[0] and turned[1] == 0.0, "%s: the other's view is let alone, it moved by %.3f degrees" % [title, rad_to_deg(turned[1])])
		check(token.cue.visible, title + ": both have the mark")
		# Not while something is being explained, which may be more than one thing in turn
		check(words or await until(func() -> bool: return token.cue._words.modulate.a > 0.5, 50.0), title + ": both have the words")
		var before := HeightsLevel.tokens()
		await meet("shown")
		if not won:
			_stand({TokenArcade = Vector3(20.5, 0.65, 39.6), RailwayToken = Vector3(26.7, 0.65, -22.1), TokenLake = Vector3(-34, 0.25, 36.3)}[title])
			await wait(0.3)
			await press(token)
		check(await until(func() -> bool: return level.get_node_or_null("Play/" + title) == null, 4.0), title + ": the other takes it, and it is gone with its mark")
		await wait(0.5 + Coop.link.round_trip)
		check(HeightsLevel.tokens() == before + 1, "%s: counted once, %d" % [title, HeightsLevel.tokens()])
		check((level.hud as Hud).vitals.carried._now.count(Carried.HELD) == before + 1, "%s: both see how many there are: %s" % [title, (level.hud as Hud).vitals.carried._now])
		await meet("taken")
	await compare("tokens")

## Stand there with one's back to it.
func _away_from(thing: Node3D, at: Vector3) -> void:
	_stand(at)
	me.view.set_facing(atan2(at.x - thing.global_position.x, at.z - thing.global_position.z) + PI, 0.0)

## Until the time is up, one shot every 0.7 s at the best duck near this one's half.
func _shoot_them(stall: HeightsGallery) -> void:
	var time := 0.0
	var mid := 33.3 if host else 30.7
	while stall.playing:
		await get_tree().physics_frame
		time += 1.0 / 60.0
		var eye := me.view.aim_origin()
		var pick: HeightsDuck
		for d: HeightsDuck in stall._ducks:
			if d.down <= 0.0 and (not pick or d.worth > pick.worth) and absf(d.global_position.x - mid) < 2.4:
				pick = d
		if pick:
			var v: float = HeightsGallery.LANES[pick.lane].v * 1.25
			face(pick.global_position + Vector3(v * eye.distance_to(pick.global_position) / 55.0, 0.12, 0))
		click(pick != null and fmod(time, 0.7) < 0.1)
	click(false)

func _shoot_a_duck(stall: HeightsGallery) -> void:
	var wait_ := 0.0
	var pick: HeightsDuck
	while stall.playing and stall.points == 0 and wait_ < 14.0:
		await get_tree().physics_frame
		wait_ += 1.0 / 60.0
		var eye := me.view.aim_origin()
		if not pick or pick.down > 0.0 or absf(pick.global_position.x - 32.0) > 3.5:
			pick = null
			for d: HeightsDuck in stall._ducks:
				if d.lane == 0 and d.down <= 0.0 and absf(d.global_position.x - 32.0) < 3.0:
					pick = d
			continue
		var to := pick.global_position + Vector3(1.5 * 1.25 * eye.distance_to(pick.global_position) / 55.0, 0.12, 0)
		face(to)
		click(fmod(wait_, 0.7) < 0.1 and wait_ > 0.7)
	click(false)

## Both stand in it for a while, side by side, and stay there.
func _ride(on: Node3D, spot: Vector3, what: String, time: float) -> void:
	await meet("ride " + what)
	var mine := spot * Vector3(1 if host else -1, 1, 1)
	_stand(on.global_transform * mine)
	await wait(1.0)
	var from := on.global_position
	var worst := 0.0
	var apart := 0.0
	var end := Time.get_ticks_msec() + int(time * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		worst = maxf(worst, (on.global_transform.affine_inverse() * me.global_position).distance_to(mine))
		apart = maxf(apart, (on.global_transform.affine_inverse() * partner.global_position).distance_to(mine * Vector3(-1, 1, 1)))
	check(on.global_position.distance_to(from) > 2.0, "%s carries them %.1f m" % [what, on.global_position.distance_to(from)])
	check(worst < 0.6 and apart < 0.7, "both stay in %s: this one %.2f m from its place at worst, the other %.2f" % [what, worst, apart])
	await meet("rode " + what)
