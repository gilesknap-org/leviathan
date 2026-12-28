extends "res://levels/heights/test/pair_day.gd"
# Two games go through what the Cisterns share by a clock, a flag or a moment: the pools, the wall, the lake and what comes after.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l3_cisterns/test/pair_tide.gd delay=40 loss=2 most=600 rooms=pools+wall+lake    or cards, locks, lost, spoiled

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	calm = true
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.loadout.give_weapon(&"grapple")
		if args[2].begins_with("spoiled"):
			for id: StringName in [&"puzzle_cards", &"l3_at_her", &"l3_lake"]:
				Game.set_flag(id)
		Game.start_level(&"l3_cisterns")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l3_cisterns", 120.0 if DisplayServer.get_name() == "headless" else 400.0), "both are in the Cisterns"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			if zone.name not in _spared():
				zone.load_state(true)
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("_" + part_)
	await _meet("end")

## The fights that are left to happen.
func _spared() -> Array:
	return [&"Stand"]

func _swim() -> CisternSwim:
	return _level.find_children("*", "CisternSwim", true, false)[0]

func _put(at: Vector3, yaw := 0.0) -> void:
	_player.place(Transform3D(Basis(Vector3.UP, yaw), at))

## Hold on to this one thing, pressing only once it is in view, until `done`. The button stays down.
func _grip(handle: Handle, done: Callable, longest: float) -> bool:
	var time := 0.0
	while not done.call():
		if time > longest:
			return false
		_look(handle.use_point())
		_bot._key("use", handle.holder == _player or _player.interact.target == handle)
		await _tick()
		time += 1.0 / 60.0
	return true

func _secs(time: float) -> void:
	await _ticks_until(func() -> bool: return false, time)

# ---- the water ---------------------------------------------------------

func _pools() -> void:
	if host:
		WorldFx.current.time = 3.0
	# The clock itself comes right slowly after a load
	var beat := 0.0
	var theirs: Variant = 9.0
	for i in 12:
		await _secs(2.0)
		beat = WorldFx.current.time - Coop.clock()
		theirs = await _swap("beat%d" % i, beat)
		if absf(beat - theirs) < 0.08:
			break
	_good(absf(beat - theirs) < 0.08, "both have the same tide, to %.3f s" % absf(beat - theirs))
	var worst := 0.0
	for i in 120:
		await _tick()
		for raft: CisternRaft in _level.find_children("*", "CisternRaft", true, false):
			worst = maxf(worst, absf(raft.position.y - raft._base - raft.ride - raft.lift - (WorldFx.tide if raft.tidal else 0.0)))
	_good(worst < 0.15, "the rafts ride it here: %.2f m off at most" % worst)
	# Each machine moves its own, with all that hangs on it
	if host:
		_good(not Coop.world.movers.any(func(n: Node) -> bool: return is_instance_valid(n) and (n is CisternRaft or n.get_parent() is CisternRaft)), "and nobody else moves them")
	# One swims, and the other is in the cave below that very pool
	var pool := _find("UpperPool") as CisternPool
	var swim := _swim()
	_put(Vector3(-7, 29.0, 24) if host else Vector3(-3, 31.0, 21))
	await _meet("one above the other")
	var below := 0
	var lost := 0
	for i in 120:
		await _tick()
		if host:
			_put(Vector3(-7, 29.0, 24))
		elif _pal().motor.water == pool and _pal().global_position.y < pool.bed - 0.7:
			below += 1
			lost += int(pool.surface_y() < -1000.0)
	if not host:
		_good(below > 30 and lost == 0, "the water carries whoever swims, with the other in the cave below it for %d ticks: %d without" % [below, lost])
	# Out of breath on the bed: down, and up to where the other can come
	# The walker's own way of helping is not wanted here: it lets no time go by for whoever is down
	helping = true
	if host:
		WorldFx.current.time = 3.0
	_put(Vector3(4, -0.6, 4) if not host else Vector3(5.4, 0.4, 4))
	await _meet("in the lower pool")
	if not host:
		_player.invulnerable = false
		_player.health = 12.0
		Input.action_press(&"crouch")
		await _ticks_until(func() -> bool: return swim.under, 4.0)
		swim.breath = 0.4
		_good(await _ticks_until(func() -> bool: return not _player.alive, 8.0), "out of breath they fall, at %s" % _here())
		Input.action_release(&"crouch")
	else:
		_good(await _ticks_until(func() -> bool: return _pal().down, 20.0), "the other is seen to fall")
	await _secs(5.0)
	var water := (_find("LowerPool") as CisternPool).global_position.y
	var body: Player = _pal() if host else _player
	_good(body.global_position.y > water - 1.2, "and floats: %.2f m under, on %s side" % [water - body.global_position.y, "the other" if host else "their own"])
	if host:
		var helped := await _press_long(body.global_position + Vector3.UP * 0.4, func() -> bool: return not _pal().down, 20.0)
		_good(helped, "help comes swimming, from %s to %s" % [_here(), body.global_position])
	else:
		_good(await _ticks_until(func() -> bool: return _player.alive, 25.0), "helped up in the water")
		_player.invulnerable = true
	helping = false
	await _meet("dry again")

# ---- the wall ----------------------------------------------------------

func _wall() -> void:
	_put((_find("AtHer") as Node3D).global_position + Vector3(0.0 if host else 0.9, 0, 0))
	await _meet("at the wreck")
	if host:
		for id: StringName in [&"l3_at_her", &"puzzle_cards"]:
			Game.set_flag(id)
	_good(await _until(func() -> bool: return bool(Game.flag(&"l3_found")) and not Story.in_cutscene, 60.0), "both have seen the scene")
	await _secs(1.5)
	_good(_player.global_position.distance_to(_pal().global_position) < 6.0, "and stand together after it: %.1f m" % _player.global_position.distance_to(_pal().global_position))
	if host:
		Game.set_flag(&"l3_fork")
	await _secs(1.0)
	var strike := _find("Strike") as CisternStrike
	var wall := _find("Wall") as CisternMembrane
	await _meet("at the wall")
	if not host:
		_put(strike.use_point() * Vector3(1, 0, 1) + Vector3(0, 33.6, 0) + strike.global_basis.z * 0.6)
		await _secs(0.6)
		_good(await _press(strike.use_point(), func() -> bool: return _noted("struck"), 0.0), "the guest strikes: %s" % strike.prompt(_player))
	elif await _ticks_until(func() -> bool: return strike._heard, 20.0):
		_note("struck")
	_good(await _ticks_until(func() -> bool: return wall._shape.disabled, 30.0), "the wall is open here")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l3_wall_open")), 3.0), "and known to be")
	await _meet("open")

# ---- a save from in between -------------------------------------------

## Saved when somebody had reached her, or the lake, and what comes of it had not come: it comes when they are there again.
func _spoiled() -> void:
	# What is lost on the line just after loading is sent again only seconds later
	_good(await _ticks_until(func() -> bool: return not Game.flag(&"l3_at_her") and not Game.flag(&"l3_lake"), 20.0), "neither counts as reached")
	await _meet("not reached")
	_put((_find("AtHer") as Node3D).global_position + Vector3(0.0 if host else 0.9, 0, 0))
	_good(await _until(func() -> bool: return bool(Game.flag(&"l3_found")) and not Story.in_cutscene, 60.0), "the scene comes to both")
	await _meet("found")
	_put(Vector3(5, 23.5, 90) if host else Vector3(3, 23.5, 90), PI)
	_good(await _ticks_until(func() -> bool: return (_find("Finale") as CisternFinale).running, 10.0), "and the last stand begins")

# ---- the lake, lost ----------------------------------------------------

## Both fall in the last stand: it can be begun once more, and nothing of the first time is left over.
func _lost() -> void:
	helping = true
	var check := _level.find_children("*", "Checkpoint", true, false).reduce(func(best: Checkpoint, c: Checkpoint) -> Checkpoint:
		return c if not best or c.global_position.distance_to(Vector3(5, 23.5, 80)) < best.global_position.distance_to(Vector3(5, 23.5, 80)) else best, null) as Checkpoint
	if host:
		check.activate()
		_say("saved at %s" % check.name)
	await _meet("saved")
	for turn in 2:
		var stand := _find("Finale") as CisternFinale
		_good(not stand.running and not stand._ended and not Game.flag(&"l3_lake"), "nothing has begun, turn %d" % turn)
		# The first time they look out over the water; the second time they only stay by it, with their backs to it
		_put(Vector3(5, 23.5, 90.0 + 3.0 * turn) if host else Vector3(3, 23.5, 90.0 + 3.0 * turn), 0.0 if turn else PI)
		if turn:
			await _secs(5.0)
			_good(not stand.running, "not at once for somebody who does not look")
		_good(await _ticks_until(func() -> bool: return stand.running, 8.0), "it begins, turn %d" % turn)
		if turn == 1:
			break
		_good(await _ticks_until(func() -> bool: return stand.time > 12.0, 25.0), "and goes on")
		await _meet("before the fall")
		var before := _level.get_instance_id()
		_player.invulnerable = false
		_player.take_hit(Hit.make(900.0, &"bullet", _player, _player.global_position + Vector3.UP, Vector3.UP))
		_good(await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level.get_instance_id() != before and _both(), 90.0), "both down: they are put back")
		_take_over()
		_hands(false)
		await _secs(2.0)
		await _meet("back")
	helping = false

# ---- the lake ----------------------------------------------------------

func _lake() -> void:
	var stand := _find("Finale") as CisternFinale
	var said: Array[String] = []
	Game.toast.connect(func(text: String, _icon: StringName) -> void: said.append(text))
	# On the shore, but not to look at the water: both can turn round and go home
	_put(Vector3(7, 23.5, 86) if host else Vector3(5, 23.5, 90))
	await _secs(3.0)
	_good(not Game.flag(&"l3_lake"), "nothing begins for two who only pass by")
	await _meet("passed by")
	_put(Vector3(5, 23.5, 90) if not host else Vector3(12.5, 23.9, 60), PI)
	await _secs(3.0)
	_good(not Game.flag(&"l3_lake"), "with one at the shore nothing begins")
	if not host:
		_good(said.any(func(t: String) -> bool: return t.begins_with("Wait for")), "and they are told: %s" % [said])
	await _meet("alone at the shore")
	if host:
		_put(Vector3(3, 23.5, 90), PI)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l3_lake")) and stand.running, 5.0), "with both it does")
	var strays := [0]
	if not host:
		get_tree().node_added.connect(func(n: Node) -> void: strays[0] += int(n is Enemy and n.get_parent() == stand))
	await _ticks_until(func() -> bool: return stand.time > 16.0, 30.0)
	var theirs: Variant = await _swap("time", stand.time - Coop.clock())
	_good(absf(stand.time - Coop.clock() - theirs) < 0.6, "both are as far on: %.2f s apart" % absf(stand.time - Coop.clock() - theirs))
	_good(strays[0] == 0, "nobody is made twice: %d" % strays[0])
	# One of them runs into the guest
	var blows := [0]
	_player.hurt.connect(func(_a: float, _b: float, hit: Hit) -> void: blows[0] += int(hit.source == null))
	_player.invulnerable = host
	await _meet("in the way")
	if host:
		_good(await _ticks_until(func() -> bool:
			for e in stand._runners:
				if is_instance_valid(e) and e.alive:
					e.global_position = _pal().global_position + Vector3(0.7, 0.1, 0)
					e.velocity = Vector3(-5, 0, 0)
					stand._herd(e)
					return true
			return false, 10.0), "somebody comes by")
	else:
		_good(await _ticks_until(func() -> bool: return blows[0] > 0, 10.0), "and does not go round the guest")
		_player.invulnerable = true
	await _meet("bumped")
	if host:
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive and e not in stand._runners:
				e.take_hit(Hit.make(500.0, &"bullet", _player, e.aim_point(), Vector3.UP))
		stand.time = CisternFinale.LENGTH - 1.0
	var scenes: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: scenes.append(id))
	_good(await _ticks_until(func() -> bool: return stand._ended, 10.0), "it is over")
	_good(await _ticks_until(func() -> bool: return &"cs_eye" in scenes, 40.0), "the scene comes")
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"revealed")) and not Story.in_cutscene, 60.0), "and has been seen")
	var from := _player.global_position.y
	var high := [from]
	_good(await _ticks_until(func() -> bool:
		high[0] = maxf(high[0], _player.global_position.y)
		return _level.finished, 60.0), "then the chapter ends")
	_good(high[0] > from + 8.0, "and carried this one off, %.0f m up" % (high[0] - from))
	_good(await _until(func() -> bool: return _level.hud._open is Summary, 20.0), "both see how it went")
	_good(scenes.count(&"cs_eye") == 1, "the scene came once: %s" % [scenes])

# ---- her word cards ----------------------------------------------------

func _come_to(room: PuzzleRoom) -> void:
	_player.place(Transform3D(room.global_basis, room.to_global(Vector3(0.5 if host else -0.5, 0.2, 1.6))))

## One at the switch, the other behind the sheet; after three strips they change places.
func _cards() -> void:
	var room := _find("Puzzle_cards") as PuzzleRoom
	await _come_to(room)
	_good(await _until(func() -> bool: return room.built() and room.get_child(0) is CardsPuzzle, 20.0), "the room is there")
	var p := room.get_child(0) as CardsPuzzle
	if not _good(p.lamp != null and not p.lamp.one, "it is laid out for two"):
		return
	if host:
		await _on_foot([Vector3(0, 0, 0.8), Vector3(0, 0, -1.2)], room)
		_note("inside")
	else:
		await _ticks_until(func() -> bool: return _noted("inside"), 20.0)
	_good(await _ticks_until(func() -> bool: return p.lamp.lit, 3.0), "the lamp burns as they come in")
	_good(await _ticks_until(func() -> bool: return not p.lamp.lit, 10.0), "and goes out")
	if not host:
		await _on_foot([Vector3(0, 0, 0.8), Vector3(0, 0, -1.2)], room)
	for turn in 2:
		var holds := host == (turn == 1)
		await _meet("cards %d" % turn)
		if holds:
			await _on_foot([Vector3(1.3, 0, -1.7), Vector3(2.7, 0, -3.0)], room)
			_good(await _grip(p.lamp._switch, func() -> bool: return p.lamp.lit, 6.0), "the lamp is held: %s" % _button(p.lamp._switch))
			await _grip(p.lamp._switch, func() -> bool: return _noted("hung %d" % turn), 150.0)
			_bot._key("use", false)
			await _on_foot([Vector3(1.3, 0, -1.7), Vector3(0, 0, -1.2)], room)
			continue
		var fingers := Fingers.new()
		add_child(fingers)
		fingers.setup(_player, p, false)
		for i in range(0, 3) if turn == 0 else range(3, 5):
			var strip := p.strip(CardsPuzzle.CARDS[i])
			await _on_foot([Vector3(-1.6, 0, -0.6), Vector3(-3.0, 0, -0.6), Vector3(-3.0, 0, clampf(p.to_local(strip.global_position).z, -4.0, -1.0))], room)
			_good(await _ticks_until(func() -> bool: return p.lamp.shows(strip), 20.0), "%s can be read there" % CardsPuzzle.CARDS[i])
			if not await _take(fingers, strip):
				return
			_good(p.pegs.held == strip, "it is in the hand: %s" % p.pegs.held)
			await _on_foot([Vector3(-3.0, 0, -4.9), Vector3(-1.7, 0, -5.0), Vector3(CardsPuzzle.card_x(i), 0, -4.75)], room)
			_good(not p.lamp.shows(strip), "and is blank out here")
			if not await _take(fingers, p.pegs.slots[5 + i]):
				return
			_good(strip.value == 5 + i, "hung as number %d: %s" % [i, strip.value])
			await _on_foot([Vector3(-1.7, 0, -5.0), Vector3(-3.0, 0, -4.9)], room)
		fingers.queue_free()
		_note("hung %d" % turn)
		await _on_foot([Vector3(-3.0, 0, -0.6), Vector3(0, 0, -1.2)], room)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"puzzle_cards")) and p.is_solved, 5.0), "it is the answer")
	_good(await _ticks_until(func() -> bool: return p.lamp.one and not p.lamp._switch.enabled, 5.0), "and the sheet is drawn aside")
	await _meet("cards done")

func _take(fingers: Fingers, what: PuzzlePiece) -> bool:
	var there := false
	for i in 6:
		there = await fingers.aim(what)
		# On a slow machine several ticks go by between two pictures, and what the mouse did in them comes later, all at once
		for k in 3:
			await get_tree().process_frame
		await fingers.tick(2)
		there = there and _player.interact.target == what
		if there:
			break
	if not _good(there, "%s is under the eye, from %s: %s" % [what.name, _here(), _player.interact.target]):
		_note("hung 0")
		_note("hung 1")
		return false
	fingers.button(true)
	await fingers.tick(3)
	fingers.button(false)
	await fingers.tick(25)
	return true

# ---- the locks ---------------------------------------------------------

const RAFT := Vector3(-37.9, 0, 4.4)
const FIRST_LEDGE := Vector3(-40.3, 5.8, 2.2)
const LANDING := Vector3(-46.0, 8.3, -8.5)
const LAST_LEDGE := Vector3(-46.2, 10.1, -21.0)

## Holding forward and jumping towards a place, as whoever wants to get up there does, until their feet are as high as `top`.
func _climbs_to(to: Vector3, top: float, longest: float) -> bool:
	var time := 0.0
	var best := -INF
	while time < longest:
		var at := _player.global_position
		best = maxf(best, at.y)
		if at.y > top and _player.is_on_floor():
			break
		_look(Vector3(to.x, _player.view.aim_origin().y, to.z))
		_bot._key("forward", true)
		_bot._key("jump", fmod(time, 0.9) < 0.7)
		await _tick()
		time += 1.0 / 60.0
	for key: String in ["forward", "jump"]:
		_bot._key(key, false)
	_say("      climbing: feet %.2f at the most, wanted %.2f, %.1f s" % [best, top, time])
	return _player.global_position.y > top

func _raft_top() -> float:
	return (_find("RaftStair") as Node3D).global_position.y

func _pumps(locks: PairLocks, id: String, until: String) -> void:
	var handle: Handle = locks._handles[PairLocks.PUMPS.map(func(p: Array) -> String: return p[0]).find(id)]
	var stand := handle.get_parent() as Node3D
	_put(stand.to_global(Vector3(0, 0.6, 1.0)))
	await _secs(0.5)
	_good(await _grip(handle, func() -> bool: return locks.hands(id) > 0 if host else absf(locks.q) > 0.05, 6.0), "%s is pumped from %s: %s" % [id, _here(), _button(handle)])
	await _grip(handle, func() -> bool: return _noted(until), 60.0)
	_bot._key("use", false)

func _locks() -> void:
	var locks := _find("PairLocks") as PairLocks
	if not _good(locks != null and locks._handles.size() == 4 and locks._raft != null, "four pumps, and the raft"):
		return
	_good(locks._afloat[0].size() == 3 and locks._afloat[1].size() == 3, "pool, pads and sheet go together in each: %s %s" % [locks._afloat[0].size(), locks._afloat[1].size()])
	var first := _find("StairPool") as CisternPool
	var second := _find("WellPool") as CisternPool
	# At rest, through a whole tide: nobody gets up by themselves, neither by the raft nor out of the water
	await _secs(1.0)
	_put(Vector3(RAFT.x, _raft_top() + 0.3, RAFT.z) if host else Vector3(-46, second.global_position.y - 1.2, -17.0))
	var top := 0.0
	await _meet("locks at rest")
	await _secs(3.0)
	if host:
		WorldFx.current.time = 3.0
	_good(not await _climbs_to(FIRST_LEDGE if host else LAST_LEDGE, 5.0 if host else 9.6, 20.0), "alone nobody gets up there")
	top = maxf(_raft_top(), 0.0)
	_say("      at rest the first lies at %.2f, the raft at %.2f, the second at %.2f" % [first.global_position.y, top, second.global_position.y])
	# From the bed of the second one gets back by the landing, at any water
	if not host:
		_put(LANDING + Vector3(0.3, -1.9, -2.4))
		await _secs(0.5)
		_good(await _climbs_to(LANDING, 8.1, 12.0), "up on the landing from below, from %s" % _here())
		_good(await _climbs_to(Vector3(-46.0, 9.6, -6.0), 9.0, 8.0), "and back up to the way in")
	await _meet("locks 1")
	# One pumps the first full, the other goes up with the raft; the second is dry meanwhile
	if host:
		_put(Vector3(RAFT.x, _raft_top() + 0.5, RAFT.z))
		_good(await _ticks_until(func() -> bool: return _raft_top() > 2.9, 15.0), "the raft goes up: %.2f" % _raft_top())
		_good(_player.global_position.y > 2.7, "with whoever stands on it: %.2f" % _player.global_position.y)
		await _ticks_until(func() -> bool: return locks.q > 0.95, 6.0)
		_good(second.global_position.y < 7.0, "and the second is drained: %.2f" % second.global_position.y)
		_good(await _climbs_to(FIRST_LEDGE, 5.2, 20.0), "up on the ledge")
		_note("up 1")
	else:
		await _pumps(locks, "Shore", "up 1")
	await _meet("locks 2")
	# Whoever pumped it full does not get to the raft in time
	if not host:
		_good(await _ticks_until(func() -> bool: return locks.q < 0.02, 4.0), "let go, it runs back")
		await _pump_and_run(locks)
	await _meet("locks 3")
	if host:
		await _pumps(locks, "Ledge", "up 2")
	else:
		_put(Vector3(RAFT.x, _raft_top() + 0.5, RAFT.z))
		await _ticks_until(func() -> bool: return _raft_top() > 2.9, 15.0)
		_good(await _climbs_to(FIRST_LEDGE, 5.2, 20.0), "the other comes up after them")
		_note("up 2")
	await _meet("locks 4")
	if host:
		await _pumps(locks, "Brink", "up 3")
	else:
		_put(Vector3(-46, 8.4, -17.0))
		await _secs(3.0)
		_good(await _climbs_to(LAST_LEDGE, 9.7, 40.0), "over, once the second is full")
		_note("up 3")
	await _meet("locks 5")
	if host:
		_put(Vector3(-46, 8.4, -17.0))
		await _secs(3.0)
		_good(await _climbs_to(LAST_LEDGE, 9.7, 40.0), "and the last one too")
		_note("up 4")
	else:
		await _pumps(locks, "Far", "up 4")
	await _meet("locks 6")
	_good(_player.global_position.distance_to(_pal().global_position) < 6.0, "both are over")
	# From then on it is the tide again: whoever is thrown back in comes out without the other
	_put(Vector3(-45.8 if host else -46.8, 11.0, -23.0))
	_good(await _ticks_until(func() -> bool: return locks.one and not locks._handles[3].enabled, 5.0), "and the water goes by the tide again")
	await _meet("locks 7")
	if not host:
		_put(Vector3(-46, 6.6, -14.0))
		await _secs(1.0)
		var out := false
		for i in 5:
			out = out or await _climbs_to(LAST_LEDGE, 9.7, 12.0)
		_good(out, "back in the second lock, and out of it alone: %s" % _here())
		_note("out alone")
	else:
		_put(Vector3(-15, 17.9, -29))
		await _ticks_until(func() -> bool: return _noted("out alone"), 70.0)
	_good(locks.one, "it stays so")
	await _meet("locks 8")

## The other way about: full, and then as fast as one can to the raft.
func _pump_and_run(locks: PairLocks) -> void:
	var handle := locks._handles[0]
	_put((handle.get_parent() as Node3D).to_global(Vector3(0, 0.6, 1.0)))
	await _secs(0.5)
	await _grip(handle, func() -> bool: return locks.q > 0.97, 12.0)
	_bot._key("use", false)
	_bot._key("sprint", true)
	var time := 0.0
	while time < 6.0 and Vector2(_player.global_position.x - RAFT.x, _player.global_position.z - RAFT.z).length() > 1.0:
		_look(Vector3(RAFT.x, _player.view.aim_origin().y, RAFT.z))
		_bot._key("forward", true)
		_bot._key("jump", fmod(time, 0.8) < 0.1)
		if time > 0.4 and time < 0.45:
			_bot.tap("dash")
		await _tick()
		time += 1.0 / 60.0
	_bot._key("sprint", false)
	var raft := _raft_top()
	_good(not await _climbs_to(FIRST_LEDGE, 5.2, 6.0), "nobody pumps and rides: at the raft after %.1f s, when it lay at %.2f" % [time, raft])
