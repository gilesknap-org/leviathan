extends "res://coop/puzzles/tests/net_acts.gd"
# Two processes play what the Workings have for two. The host plays both parts, the guest's through the rig.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l2_workings/test/pair_rooms.gd delay=40 loss=2 most=600 rooms=yard+back+fell+store+culvert+floor (gone: alone)
# Nobody can be hurt and the fights are over, but for the last one, which is held still while the Line is laid.

const LevelRig := preload("res://levels/induction/tests/rig.gd")

var plays := RoomPlays.new()
var level: Level
var me: Player
var far: Node
## They have come here on their own feet (pair_shift.gd): nobody is set down anywhere, or taken out of a fight.
var on_foot := false

var _skipping := false

## Nobody watches the scenes.
func _process(_delta: float) -> void:
	if _skipping != Story.in_cutscene:
		_skipping = Story.in_cutscene
		var press := InputEventKey.new()
		press.physical_keycode = KEY_E
		press.keycode = KEY_E
		press.pressed = _skipping
		Input.parse_input_event(press)

func _say(good: bool, text: String) -> bool:
	print(("ok   " if good else "FAIL ") + text)
	return good

func _here() -> bool:
	return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and not Story.in_cutscene and Game.level and Game.level.level_id == &"l2_workings" and is_instance_valid(CoopLine.current)

func play(args: PackedStringArray) -> void:
	var hosting := args[0] == "host"
	Settings.volatile = true
	if hosting:
		if not _say(Coop.open_game(int(args[1])) == "", "the host opens a game") or not _say(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		for id: StringName in [&"spanner", &"rivet_gun", &"breacher", &"grapple"]:
			Game.loadout.give_weapon(id)
		for id: StringName in [CoopTools.HAVE_LINE, &"l2_met_foreman", &"l2_store_quiet", &"l2_fuse_sump"]:
			Game.set_flag(id)
		Game.start_level(&"l2_workings")
	else:
		var joined := false
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			joined = await _until(func() -> bool: return Coop.active, 3.0)
			if joined:
				break
		if not _say(joined, "the guest is let in"):
			return
	if not _say(await _until(_here, 120.0), "both are in the Workings"):
		return
	level = Game.level
	me = level.player
	me.invulnerable = true
	for id: String in ["StoreStair", "LadderUp", "CulvertGate", "CulvertBolt", "HookStore"]:
		_say(level.find_child(id, true, false) == null, "%s is not there for two" % id)
	var map := (level.get_node(^"Navigation") as NavigationRegion3D).navigation_mesh.resource_path.get_file()
	_say(map == "nav_two.res", "two have their own walking map, without the stair: %s" % map)
	var rig: Node = LevelRig.new()
	rig.name = "Rig"
	level.add_child(rig)
	if not hosting:
		await _watch()
		return
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		if zone.name != &"FightForeman":
			zone.load_state(true)
	far = FarPilot.new()
	far.player = Coop.people.partner
	far.rig = rig
	rig.far = far
	level.add_child(far)
	plays.level = level
	plays.a = rig.pilot
	plays.b = far
	plays.lag = int(args[3])
	for part in args[2].split("+"):
		plays.room = level
		var from := Time.get_ticks_msec()
		var before := plays.log_.size()
		await call("_" + part)
		_say(plays.log_.size() == before, "%s in %.0f s" % [part, (Time.get_ticks_msec() - from) / 1000.0])
		for i in range(before, plays.log_.size()):
			print("      ", plays.log_[i])
		plays.a.rest()
		plays.b.rest()
		CoopLine.current.ask(&"stow", 0)
		await _frames(20)
	await _frames(60)

## The guest: does what the rig says, and tells what it was shown.
func _watch() -> void:
	var saw := {}
	while Coop.active and Coop.link.other != 0:
		await get_tree().physics_frame
		if not is_instance_valid(level) or not level.is_inside_tree():
			break
		var boss := level.find_child("Arms", true, false) as ForemanArms
		if boss and boss.rings[0].visible:
			saw["the bare lug"] = true
		if boss and boss.him.open > 0.0 and boss.rest[0] > 0.0:
			saw["him on his knees"] = true
		if (level.get_node(^"Play/PairCulvert") as PairCulvert).gate.is_open:
			saw["the culvert open"] = true
		if (level.get_node(^"Play/PairStore") as PairStore).lift.ore > 1.0:
			saw["the skip fill"] = true
	print("      the guest saw %s" % [", ".join(PackedStringArray(saw.keys()))])

func _set_down(a: Vector3, b: Vector3) -> void:
	if on_foot:
		return
	var at := [a, b]
	for i in 2:
		Pair.by_slot(i).place(Transform3D(Basis.IDENTITY, plays.room.to_global(at[i])))
	await _frames(40)
	plays.check(await _until(func() -> bool: return Coop.people.partner.global_position.distance_to(plays.room.to_global(b)) < 1.5, 15.0), "the guest never came to %s, and is at %s" % [b, Coop.people.partner.global_position])

## Round whatever is in the way, as the level's own paths go.
func _by_path(who: Pilot, to: Vector3) -> bool:
	var way := NavigationServer3D.map_get_path(level.get_world_3d().navigation_map, who.player.global_position, to, true)
	var steps := []
	for at in way.slice(1):
		steps.append(plays.room.to_local(at))
	if not plays.check(not steps.is_empty() and way[-1].distance_to(to) < 1.0, "there is no path from %s to %s, only to %s" % [who.player.global_position, to, way[-1] if way else Vector3.INF]):
		return false
	# Corners are cut: a prop that has been shot down lies wider than the paths know
	var near := who.near
	who.near = 0.6
	var ok := steps.size() < 2 or await plays.go(who, steps.slice(0, -1), 12.0)
	who.near = near
	return ok and await plays.go(who, steps.slice(-1), 12.0)

# ---- Dead Weight -------------------------------------------------------

func _store() -> void:
	var p := plays
	var here := level.get_node(^"Play/PairStore") as PairStore
	# On foot one of them may have been put up there in the middle of the fight
	var again := bool(Game.flag(PairStore.LADDER)) or not here._been_up.is_empty()
	if not await _one_up():
		return
	if not await p.go(p.a, [Vector3(-77.2, 0, 39.6), Vector3(-75.8, 0, 39.9), Vector3(-74.4, 0, 39.3)]) or not await _by_path(p.a, Vector3(-63.1, 0, 39.6)):
		return
	p.b.look = p.a.player.global_position
	if not await p.clip(p.a, p.b.player):
		return
	await p.brace(p.b)
	p.check(again or here.has_node(^"LadderDrawnUp"), "the ladder is down with only one up")
	p.check(await p.haul_in(p.b, p.a, Vector3.FORWARD, 5.4), "whoever stayed below was not hauled up: %s" % p.at(p.a))
	p.check(await p.until(func() -> bool: return here.has_node(^"StoreLadder"), 6.0) and bool(Game.flag(PairStore.LADDER)), "both have been up, and no ladder came down")

## The first is up and jumps down again before the other is hauled up: the room can be done again. Then each climbs the ladder.
func _fell() -> void:
	var p := plays
	if not await _one_up():
		return
	p.b.rest()
	await p.go(p.b, [Vector3(-63.1, 5.4, 36.4), Vector3(-63.1, 0, 38.9)])
	await p.until(func() -> bool: return p.at(p.b).y < 0.5 and p.grounded(p.b), 3.0)
	p.check(p.at(p.b).y < 0.5 and not Game.flag(PairStore.LADDER), "one was up and is down again, at %s, ladder %s" % [p.at(p.b), Game.flag(PairStore.LADDER)])
	var from := p.log_.size()
	await _store()
	if p.log_.size() > from:
		return
	var ladder := level.get_node(^"Play/PairStore/StoreLadder") as Ladder
	for who: Pilot in [p.a, p.b]:
		await _set_down(Vector3(-71.5, 0.1, 27.0), Vector3(-73.4, 0.1, 27.6)) if who == p.a else await _set_down(Vector3(-73.4, 0.1, 27.6), Vector3(-71.5, 0.1, 27.0))
		if not p.check(ladder.can_use(who.player), "%s is not offered the ladder at %s" % [who.player.name, p.at(who)]):
			continue
		if who.m:
			ladder.use(who.player)
		else:
			who.use(ladder)
			who.look = ladder.line(1.5)
			await p.until(func() -> bool: return not who.using() and who.player.motor.mode == PlayerMotor.Mode.LADDER, 4.0)
			who.look = Vector3.INF
		who.stick = Vector2(0, -1)
		p.check(await p.until(func() -> bool: return p.at(who).y > PairStore.DECK - 0.15 and p.grounded(who), 8.0), "%s did not climb it: %s" % [who.player.name, p.at(who)])
		who.rest()
		await p.secs(0.5)

## The partner is up, and then gone from the game: whoever is left gets the ladder. Last of all, for nobody comes back.
func _gone() -> void:
	var p := plays
	if not await _one_up():
		return
	var here := level.get_node(^"Play/PairStore") as PairStore
	FileAccess.open(OS.get_environment("XDG_DATA_HOME").get_base_dir().path_join("cable_out"), FileAccess.WRITE).close()
	p.check(await _until(func() -> bool: return not Coop.together(), 40.0), "the partner is still there")
	p.check(not here.has_node(^"StoreLadder"), "the ladder came down at once")
	p.check(await _until(func() -> bool: return here.has_node(^"StoreLadder"), CoopTale.ALONE + 15.0), "no ladder for the one who is left")

func _one_up() -> bool:
	var p := plays
	var here := level.get_node(^"Play/PairStore") as PairStore
	var lift := here.lift
	await _set_down(Vector3(-67.7, 0.1, 40.2), Vector3(-64.4, 0.1, 37.6))
	p.check(lift.p > 0.95 and lift.awake(), "the cage does not hang at the deck: %.2f" % lift.p)
	if not await p.clip(p.a, lift.ring):
		return false
	await p.brace(p.a)
	p.a.stick = Vector2(0, 1)
	# The skip leaks for up to 12 s before it is the lighter one, and the way down takes 6
	if not p.check(await p.until(func() -> bool: return lift.p < 0.03, 24.0), "the cage could not be weighed down: %.2f, weights %s, line %.1f of %.1f" % [lift.p, lift.weights(), p.line.used, p.line.length]):
		return false
	await p.go(p.b, [Vector3(-65.6, 0, 36.2), Vector3(-67.7, 0, 36.0)])
	p.check(lift.weights().x > 1.5, "nobody is in the cage: %s at %s" % [lift.weights(), p.at(p.b)])
	p.a.stick = Vector2.ZERO
	await p.brace(p.a, false)
	await p.let_line_go(p.a)
	await p.secs(1.0)
	p.check(lift.p < 0.1, "the cage left without its load: %.2f" % lift.p)
	# A prop stands by the hopper, and paths go through those
	if not await _by_path(p.a, Vector3(-74.4, 0, 39.3)) or not await p.go(p.a, [Vector3(-75.8, 0, 39.9), Vector3(-77.2, 0, 39.6), Vector3(-77.6, 0, 37.9)]):
		return false
	await p.use(p.a, here.chain)
	if not p.check(await p.until(func() -> bool: return lift.p > 0.96, 12.0), "the skip did not lift the cage: %.2f, weights %s" % [lift.p, lift.weights()]):
		return false
	if not await p.go(p.b, [Vector3(-65.4, 5.4, 36.0), Vector3(-63.1, 5.4, 36.0), Vector3(-63.1, 5.4, 36.7)]):
		return false
	return true

# ---- the culvert -------------------------------------------------------

func _culvert() -> void:
	var p := plays
	var here := level.get_node(^"Play/PairCulvert") as PairCulvert
	p.room = here
	await _set_down(Vector3(-0.6, 0.2, 3.0), Vector3(0.6, 0.2, 3.0))
	var d := here.gate
	await p.go(p.a, [Vector3(-0.3, 0, 1.8), Vector3(-0.8, 0, 0.8)])
	await p.go(p.b, [Vector3(0.3, 0, 1.8), Vector3(0.8, 0, 0.8)])
	await p.grip(p.a, d.handles[0])
	await p.ticks(60)
	p.check(not d.is_open, "one opens it alone")
	await p.grip(p.b, d.handles[1])
	p.check(await p.until(func() -> bool: return d.is_open, 5.0), "it did not open: hands %d %d" % [d.hands("Handle0"), d.hands("Handle1")])
	p.a.rest()
	p.b.rest()
	p.check(bool(Game.flag(&"l2_culvert")), "the level does not know")
	await p.secs(1.0)
	await p.go(p.a, [Vector3(0, 0, 0.9), Vector3(0.4, 0, -2.6)])
	await p.go(p.b, [Vector3(0, 0, 0.9), Vector3(0.4, 0, -1.4)])

# ---- the Switchyard ----------------------------------------------------

func _yard() -> void:
	var p := plays
	var room := level.find_children("*", "SwitchyardPuzzle", true, false)[0] as SwitchyardPuzzle
	var yard := room.yard
	if not p.check(yard != null, "the Switchyard is not laid out for two"):
		return
	p.room = room
	await _set_down(Vector3(0, 0.7, -2.8), Vector3(-1.0, 0.1, -6.2))
	if on_foot:
		await p.go(p.a, [Vector3(0, 0, 1.2)])
		var door := level.get_node(^"Play/SwitchyardDoor") as Door
		if not door.is_open:
			var near: Interactable = door._handles[0] if door._handles[0].use_point().distance_to(p.a.player.global_position) < door._handles[1].use_point().distance_to(p.a.player.global_position) else door._handles[1]
			await p.use(p.a, near)
			await p.secs(1.0)
		if not await p.go(p.a, [Vector3(0, 0, -0.9), Vector3(0, 0.6, -2.8)], 14.0) \
				or not await p.go(p.b, [Vector3(0, 0, 1.2), Vector3(0, 0, -0.9), Vector3(-3.9, 0, -0.9), Vector3(-3.9, 0, -6.2)], 14.0):
			return
	var cab := func(at: Vector3) -> Vector3: return room.to_local(yard.engine().to_global(at))
	await p.go(p.b, [cab.call(Vector3(0.42, 0, 1.7)), cab.call(Vector3(0.42, 0.4, 0.05))])
	if not p.check(yard.in_cab(p.b.player), "the driver is not in the cab: %s" % yard.engine().to_local(p.b.player.global_position)):
		return
	var tester: Object = load("res://tests/test_yard_two.gd").new()
	var answer: Array = tester._answer()
	tester.free()
	var at_frame := true
	# On either machine the scale carries what stands on it, all the way on and off
	var scale := func() -> bool:
		var on := 0.0
		for i in 3:
			if room.cells[i] == "W0":
				on = SwitchyardPuzzle.WEIGHT[i]
		return is_equal_approx(room._dial.reading, on)
	p.check(await p.until(scale, 2.0) and room._dial.reading == 3.0, "the engine stands on the scale and it says %s" % room._dial.reading)
	var half := [false]
	var look := func() -> void: half[0] = half[0] or room._dial.reading > 0.1 and room._dial.reading < 2.9
	get_tree().process_frame.connect(look)
	for move: Array in answer:
		if move[0] == "hook":
			await _to_frame(false) if at_frame else null
			at_frame = false
			var was := yard.hooked()
			var to: Vector3 = cab.call(Vector3(-0.86, 0, 1.45))
			if room.cells[0][0] == "L" and (room.cells[1][0] == "M" or room.cells[2][0] == "M"):
				# On the far road, and something on the near one: in between them from the end that is free, only as far as an arm
				# reaches, for the roads run together there
				var end := -1.0 if "P" not in room.cells and "W0" not in room.cells else 1.0
				await p.go(p.a, [Vector3(end * (room._long * 0.5 + 0.3), 0, -6.4), Vector3(end * (room._long * 0.5 + 0.3), 0, SwitchyardPuzzle.MIDDLE), Vector3(room.to_local(yard._hook.global_position).x + end * 0.6, 0, SwitchyardPuzzle.MIDDLE)])
			else:
				await p.go(p.a, [Vector3(to.x, 0, -5.9), to])
			await p.use(p.a, yard._hook)
			if not p.check(await p.until(func() -> bool: return yard.hooked() != was, 2.0), "the hook was not thrown"):
				return
			if absf(p.at(p.a).z - SwitchyardPuzzle.MIDDLE) < 0.8:
				var end := signf(p.at(p.a).x) if "P" not in room.cells and "W0" not in room.cells else 1.0
				await p.go(p.a, [Vector3(end * (room._long * 0.5 + 0.3), 0, SwitchyardPuzzle.MIDDLE), Vector3(end * (room._long * 0.5 + 0.3), 0, -5.6)])
			else:
				await p.go(p.a, [Vector3(p.at(p.a).x, 0, -5.6)])
			continue
		var dir: int = move[1]
		var want: Array = move[4]
		if (move[2] or move[3]) and not at_frame:
			await _to_frame(true)
			at_frame = true
		for i in 2:
			if move[2 + i]:
				await p.go(p.a, [Vector3([-1.55, 1.55][i], 0.6, -3.35)])
				await p.grip(p.a, yard._levers[i])
		var lever := yard._drive[0 if dir < 0 else 1]
		p.b.grip(lever)
		for i in 60 * 12:
			p.b.look = lever.use_point()
			await p.ticks(1)
			if room.cells == want and yard.way == 0 or yard.way != 0 and yard.next == want:
				break
		p.b.let_go()
		await p.until(func() -> bool: return yard.way == 0, 8.0)
		p.a.let_go()
		await p.ticks(8 + p.lag)
		p.check(await p.until(scale, 2.0), "%s: it stands at %s and the scale says %s" % [move, room.cells, room._dial.reading])
		if not p.check(room.cells == want, "%s: it stands at %s, driver at %s, hands %s" % [move, room.cells, yard.engine().to_local(p.b.player.global_position), yard._held]):
			return
		if not p.check(yard.in_cab(p.b.player), "the driver fell out: %s" % yard.engine().to_local(p.b.player.global_position)):
			return
	get_tree().process_frame.disconnect(look)
	p.check(half[0], "the scale jumps when the engine rolls off it")
	p.check(await p.until(func() -> bool: return bool(Game.flag(&"puzzle_switchyard")), 8.0), "it is not solved: %s" % [room.cells])
	if on_foot:
		await _until(func() -> bool: return not Story.in_cutscene and p.a.player.controlled, 20.0)
		if not at_frame:
			await p.go(p.a, [Vector3(-3.9, 0, -5.8), Vector3(-3.9, 0, -0.9)], 14.0)
		else:
			await p.go(p.a, [Vector3(0, 0.6, -2.7), Vector3(0, 0, -0.9)], 14.0)
		await p.go(p.a, [Vector3(0, 0, -0.9), Vector3(0.5, 0, 2.2)], 14.0)
		var out: Vector3 = cab.call(Vector3(0.42, 0, 1.9))
		var x := 3.9 if out.x > 0.0 else -3.9
		await p.go(p.b, [out, Vector3(out.x, 0, -5.9), Vector3(x, 0, -5.8), Vector3(x, 0, -0.9), Vector3(0, 0, -0.9), Vector3(-0.5, 0, 2.2)], 14.0)

## Up to the frame, or down from it and round to the rails.
func _to_frame(up: bool) -> void:
	var p := plays
	var x := 3.9 if p.at(p.a).x > 0.0 else -3.9
	var way := [Vector3(0, 0.6, -2.7), Vector3(0, 0, -0.9), Vector3(x, 0, -0.9), Vector3(x, 0, -5.8)]
	if up:
		way.reverse()
	await p.go(p.a, way, 14.0)

# ---- the lift, both ways -----------------------------------------------

## Down and up together, waited for, turned back for whoever stepped off, and called by one from either end. Before the floor.
func _back() -> void:
	var p := plays
	var lift: WorkingsLift = level.get("lift")
	var lever: Interactable = level.get("lever")
	var ways: LiftWays = level.get("_ways")
	Game.set_flag(&"l2_power")
	var both_at := func(y: float) -> bool: return absf(p.at(p.a).y - y) < 1.5 and absf(p.at(p.b).y - y) < 1.5
	var stopped := func(stop: int) -> bool: return lift.stop == stop and not lift.moving
	await _set_down(Vector3(1.2, 0.1, 0.5), Vector3(-1.0, 0.1, 0.5))
	if not await p.use(p.a, lever) or not p.check(await p.until(func() -> bool: return stopped.call(1), 25.0) and both_at.call(-36.0), "it did not take both down: %s, %s" % [p.at(p.a), p.at(p.b)]):
		return
	await p.secs(1.5)
	# One off it: Up waits
	await p.go(p.b, [Vector3(0, -36, 1.5), Vector3(0, -36, 5.0)])
	p.check(ways.up.prompt(p.a.player).ends_with(Coop.wait_for_them()), "Up does not wait for the other: %s" % ways.up.prompt(p.a.player))
	ways.up.use(p.a.player)
	await p.secs(0.5)
	p.check(stopped.call(1), "it left with one")
	await p.go(p.b, [Vector3(0, -36, 1.5), Vector3(-1.2, -36, 0.5)])
	if not await p.use(p.b, ways.up):
		return
	p.check(await p.until(func() -> bool: return lift.position.y > -35.6, 4.0), "the guest did not start it")
	await p.go(p.b, [Vector3(0, -35, 1.6), Vector3(0, -36, 5.2)], 3.0)
	p.check(await p.until(func() -> bool: return stopped.call(1), 12.0), "it did not come back for the one who stepped off: %.1f, %s" % [lift.position.y, p.at(p.b)])
	await p.go(p.b, [Vector3(0, -36, 1.5), Vector3(-1.2, -36, 0.5)])
	await p.go(p.a, [Vector3(1.0, -36, 1.0)])
	if not await p.use(p.b, ways.up) or not p.check(await p.until(func() -> bool: return stopped.call(0), 25.0) and both_at.call(0.0), "it did not take both up: %s, %s" % [p.at(p.a), p.at(p.b)]):
		return
	await p.secs(1.5)
	p.check(both_at.call(0.0) and not Game.flag(&"l2_riding") and Game.checkpoint_id.ends_with("CheckBridge"), "up in the yard: %s, %s, %s" % [p.at(p.a), p.at(p.b), Game.checkpoint_id])
	# One at each end: the guest below calls it, then the host above
	var health := p.b.player.health
	await _set_down(Vector3(0.2, 0.1, 5.6), Vector3(2.8, -35.9, 5.2))
	await p.secs(3.0)
	p.check(p.at(p.b).y < -35.0 and p.b.player.health == health, "whoever is below is taken for fallen: %s" % p.at(p.b))
	if not await p.use(p.b, ways.calls[1]) or not p.check(await p.until(func() -> bool: return stopped.call(1), 25.0), "it does not come down when called: %.1f" % lift.position.y):
		return
	await p.go(p.b, [Vector3(8, -36, 6)])
	await p.secs(1.0)
	p.check(p.at(p.a).y > -0.5 and not level.foreman_fight.running and not Story.in_cutscene, "the fight began with one of them in the yard")
	await p.go(p.b, [Vector3(0, -36, 5.0), Vector3(0, -36, 1.0)])
	if not await p.use(p.a, ways.calls[0]) or not p.check(await p.until(func() -> bool: return stopped.call(0), 25.0), "it does not come up when called: %.1f" % lift.position.y):
		return
	await p.secs(1.0)
	p.check(both_at.call(0.0), "together again in the yard: %s, %s" % [p.at(p.a), p.at(p.b)])

# ---- the lift floor ----------------------------------------------------

func _floor() -> void:
	var p := plays
	(level.get_node(^"Play/Lift") as WorkingsLift).load_state(1)
	# Until the guest's machine knows, it takes whoever is down there for fallen, and puts them back up
	await _frames(60)
	await _set_down(Vector3(2.5, -35.7, -8.2), Vector3(-6.5, -35.7, 7.5))
	var arms: ForemanArms = level.find_child("Arms", true, false)
	if not p.check(arms != null, "the Foreman has no arms to hook"):
		return
	var him := arms.him
	p.check(await _until(func() -> bool: return him.is_in_group(&"enemy") and him.can_process(), 15.0), "he is not awake")
	# He tears himself out of the wall first
	await _frames(320)
	him.set_physics_process(false)
	# He may have charged at them meanwhile, and be on his knees from a pillar already
	print("      . dazed as he is stopped: %.1f" % him.dazed)
	him.dazed = 0.0
	him.open = 0.0
	him.model.release()
	him._to(Enemy.State.IDLE)
	var still := func() -> void: him.model.move(0.0, 1.0 / 60.0)
	get_tree().physics_frame.connect(still)
	var pillars := level.get_node(^"Play/PairFloor")
	for i in 6:
		var ring := pillars.get_node("Pillar%d" % (i + 1)) as LineRing
		var hit := level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ring.global_position, ring.global_position + ring.global_basis.z * 0.6, Layers.WORLD))
		p.check(ring.offered() and not hit.is_empty(), "the ring of pillar %d hangs in the air at %s" % [i + 1, ring.global_position])
	him.global_position = Vector3(1.5, -35.9, -11.0)
	him.global_rotation = Vector3(0, PI, 0)
	him.model.play(&"idle")
	p.check(not arms.rings[0].visible, "his arm can be hooked with its plate on")
	him.lost[&"plate_arm_l"] = true
	him.model.detach(&"plate_arm_l", Vector3.UP)
	him.lost[&"plate_arm_r"] = true
	him.model.detach(&"plate_arm_r", Vector3.UP)
	await _frames(30)
	print("      . his lugs are at %s and %s" % [arms.rings[0].global_position, arms.rings[1].global_position])
	# On two feet nobody holds him
	var ring: LineRing = arms.rings[0] if arms.rings[0].global_position.x > arms.rings[1].global_position.x else arms.rings[1]
	if not await p.clip(p.a, ring):
		return
	await p.brace(p.a)
	p.a.stick = Vector2(0, 1)
	p.check(await p.until(func() -> bool: return not p.tool(p.a).braced, 4.0), "one holds him without a pillar")
	p.a.stick = Vector2.ZERO
	p.check(him.dazed <= 0.0, "he went down without a pillar")
	# Round the pillar at 150 degrees, on foot
	await p.go(p.a, [Vector3(4.0, -36, -7.2), Vector3(8.4, -36, -7.4), Vector3(9.4, -36, -10.4)])
	print("      . %d bends, line %.1f" % [p.line.path.bends.size(), p.line.used])
	await p.brace(p.a)
	p.a.stick = Vector2(0, 1)
	p.check(await p.until(func() -> bool: return him.dazed > 0.0, 5.0), "he does not go down with a pillar between: %s, bends %d, line %.1f of %.1f" % [p.line.ends, p.line.path.bends.size(), p.line.used, p.line.length])
	p.a.stick = Vector2.ZERO
	p.check(him.open > 3.0 and him.senses.grudge == p.b.player and not p.line.strung(), "on his knees: open %.1f, after %s, line %s" % [him.open, him.senses.grudge, p.line.ends])
	# The other arm, made fast to a pillar's ring; then he goes for somebody
	him.dazed = 0.0
	him.open = 0.0
	him._to(Enemy.State.IDLE)
	him.model.release()
	ring = arms.rings[1] if ring == arms.rings[0] else arms.rings[0]
	await _set_down(Vector3(-2.0, -35.7, -7.0), Vector3(8.0, -35.7, 7.5))
	await _frames(30)
	if not await p.clip(p.a, ring):
		return
	if not await p.clip(p.a, pillars.get_node(^"Pillar6")):
		return
	p.check(p.line.ends.all(func(e: String) -> bool: return not e.begins_with("@")), "it is not fast at both ends: %s" % [p.line.ends])
	await _by_path(p.a, Vector3(-9.0, -36, 5.0))
	get_tree().physics_frame.disconnect(still)
	him._to(Enemy.State.HUNT)
	him.set_physics_process(true)
	p.check(await p.until(func() -> bool: return him.dazed > 0.0, 12.0), "he walks off with a pillar: at %s, line %.1f of %.1f, %s" % [him.global_position, p.line.used, p.line.length, Enemy.State.keys()[him.state]])
	him.set_physics_process(false)
