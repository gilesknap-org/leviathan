extends "res://levels/heights/test/pair_day.gd"
# What two do in the Workings that one never does: what one changes is seen by the other, a gate that waits for its fuse, a fall
# with little blood left, a cab with somebody else at its levers from outside, a scene that waits for both, the last fight begun a second
# time, and coming in anew when the other is far down. By themselves, after `knock`: cut, and quits.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l2_workings/test/pair_again.gd delay=40 loss=2 most=600 rooms=fuses+home+pump+culvert+cab+knock+bore+fallen+foreman+ask+rejoin+midride

## What Anselm has for whoever tells him.
const PRESENTS := {amber = 3, injector = 1, shells = 8, rivets = 24}

var port := 0

func play(args: PackedStringArray) -> void:
	port = int(args[1])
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
		Game.start_level(&"l2_workings")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l2_workings", 120.0), "both are in the Workings"):
		return
	_skip_scenes()
	_take_over()
	_hands(false)
	if host:
		for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
			if zone.name != &"FightForeman":
				zone.load_state(true)
	for part_ in args[2].split("+"):
		await _meet("begin " + part_)
		await call("_" + part_)
	await _meet("end")

func _put(at: Vector3) -> void:
	_player.place(Transform3D(Basis.IDENTITY, at))

func _secs(time: float) -> void:
	await _ticks_until(func() -> bool: return false, time)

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

# ---- the board ---------------------------------------------------------

func _fuses() -> void:
	var board: Interactable = _level.board
	_put(board.global_position + Vector3(-0.3 if host else 0.8, 0.3, 1.24))
	await _secs(1.0)
	_good(not _level._fuse(0).visible, "the board is empty")
	await _meet("at the board")
	if host:
		Game.set_flag(&"l2_fuse_east")
		_good(await _press(board.use_point(), func() -> bool: return bool(Game.flag(&"l2_fitted_east")), 0.0), "it goes in")
	_good(await _ticks_until(func() -> bool: return _level._fuse(0).visible, 8.0), "and is seen there")
	await _secs(0.5)
	_good(board.locked_text == "Two fuses missing", "the board says so: %s" % board.locked_text)
	_good(WorldFx.current.has_power("leg1") and not WorldFx.current.has_power("leg2"), "one leg of the gantry has light")

## What both see over the health (ui/carried.gd), whoever picks up or fits: also after a reload, and for a guest who comes back.
## Asked for by itself, as it loads the level again: rooms=carried
func _carried() -> void:
	const NONE := Carried.MISSING
	const HELD := Carried.HELD
	const FITTED := Carried.FITTED
	await _shows([], "before the first fuse")
	if not host:
		# The host believes only somebody who stands there
		_put(Vector3(85.0, 4.7, -21.0))
		await _secs(1.5)
		Coop.people.use(_level.get_node("Play/FuseEast") as Pickup)
	await _shows([HELD, NONE, NONE], "the guest has taken a fuse")
	if not host:
		_put(_level.board.global_position + Vector3(0.8, 0.3, 1.24))
		await _secs(1.5)
		Coop.people.use(_level.board)
	await _shows([FITTED, NONE, NONE], "the guest has fitted it")
	if host:
		(_level.get_node("Play/FuseTimber") as Pickup).use(_player)
	await _shows([FITTED, HELD, NONE], "the host has taken another")
	if host:
		Game.checkpoint_id = "Play/CheckFitEast"
		_good(Game.save(), "saved")
		(_level.get_node("Play/FuseSump") as Pickup).use(_player)
	await _shows([FITTED, HELD, HELD], "and the third")
	# Back to the save, which has not got the third
	var was := _level.get_instance_id()
	if host:
		Game.retry(false)
	_good(await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level.get_instance_id() != was and _both(), 90.0), "both have loaded again")
	_level = Game.level
	_player = _level.player
	await _shows([FITTED, HELD, NONE], "loaded again")
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		(_level.get_node("Play/FuseSump") as Pickup).use(_player)
		_good(await _until(_both, 90.0), "and is back")
	else:
		await _secs(1.0)
		Coop.leave()
		await get_tree().create_timer(3.0).timeout
		_good(await _join(port), "the guest is let in again")
		_good(await _until(_both, 90.0), "and is in the level")
		_level = Game.level
		_player = _level.player
	await _shows([FITTED, HELD, HELD], "late")
	if host:
		_level.call(&"_fit")
	await _shows([FITTED, FITTED, FITTED], "all fitted")

func _shows(want: Array, what: String) -> void:
	await _meet(what)
	var seen := ((_level.hud as Hud).vitals as Vitals).carried
	_good(await _until(func() -> bool: return seen._now == want, 6.0), "%s: it shows %s, wanted %s" % [what, seen._now, want])
	await _meet(what + ", seen")

# ---- a fuse carried home ------------------------------------------------

## The guest has been in the yard before, and comes back to it with a fuse while the host stays behind: it is saved, and ambushed.
func _home() -> void:
	var fight: EncounterZone = _level.get_node(^"Play/FightYard2")
	var map := _player.get_world_3d().navigation_map
	var out := NavigationServer3D.map_get_closest_point(map, Vector3(-38, 0, 36)) + Vector3.UP * 0.2
	if not host:
		_put(Vector3(3.0, 0.3, 26.0))
		await _secs(1.5)
	_put(out + Vector3.RIGHT * (0.5 if host else -0.5))
	await _secs(1.5)
	await _meet("both out of the yard")
	_good(_level.zone and _level.zone.name != &"ZoneYard", "in %s at %s" % [_level.zone, _here()])
	if host:
		for id: String in ["l2_fuse_east", "l2_fuse_timber"]:
			Game.set_flag(id)
		fight.done = false
	await _meet("carrying")
	if not host:
		_put(Vector3(3.0, 0.3, 26.0))
	else:
		_good(await _ticks_until(func() -> bool: return fight.running, 4.0), "the ambush is for whoever carries it home")
		_good(_level._brought == 2, "and it is saved")
		fight.load_state(true)
		fight.running = false
		_level._switchyard.seal(false)
		Game.set_flag(&"l2_carrying", false)
		Game.set_flag(&"l2_fuse_timber", false)
	await _secs(1.0)

# ---- a scene for both ---------------------------------------------------

func _pump() -> void:
	var spot := Vector3(16.0 if host else 17.0, -8.6, 84.0)
	var said := []
	Game.toast.connect(func(text: String, _icon: StringName) -> void: said.append(text))
	if not host:
		_put(spot)
		_good(await _ticks_until(func() -> bool: return "Wait for Marlow" in said, 4.0), "whoever is first is told to wait: %s" % [said])
		await _secs(0.5)
		_good(said.count("Wait for Marlow") == 1, "and once: %s" % [said])
	await _secs(2.0)
	_good(not Game.flag(&"l2_pump_seen") and not Story.in_cutscene, "the scene waits for the other")
	await _meet("one is there")
	if host:
		_put(spot)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l2_pump_seen")), 4.0), "with both it comes")
	_good(await _until(func() -> bool: return not Story.in_cutscene, 20.0), "and is over")
	await _secs(2.0)
	await _meet("seen")
	said.clear()
	_put(Vector3(20.0, -8.6, 69.0))
	await _secs(1.0)
	await _meet("outside again")
	if not host:
		_put(spot)
	await _secs(2.0)
	_good(said.filter(func(t: String) -> bool: return t.begins_with("Wait")).is_empty(), "afterwards nobody waits: %s" % [said])

# ---- the culvert -------------------------------------------------------

func _culvert() -> void:
	var here := _find("PairCulvert") as PairCulvert
	var gate := here.gate
	var mine := gate.handles[0 if host else 1]
	for side: float in [-1.0, 1.0]:
		_put(here.to_global(Vector3(mine.position.x, 0.3, 0.36 + side * 0.9)))
		await _secs(0.8)
		await _meet("at the gate %d" % side)
		await _grip(mine, func() -> bool: return gate.is_open, 3.0)
		var seen := _player.interact.target == mine
		_bot._key("use", false)
		_good(not gate.is_open and mine.holder == null, "without its fuse it stays shut, from %s: in view %s" % [here.to_local(_player.global_position).snapped(Vector3.ONE * 0.1), seen])
		_good(not mine.ready_to_use() and mine.locked_text == "Take the Sump fuse first", "and says why")
		await _meet("shut %d" % side)
	if host:
		Game.set_flag(&"l2_fuse_sump")
	await _ticks_until(func() -> bool: return bool(Game.flag(&"l2_fuse_sump")), 5.0)
	_good(await _grip(mine, func() -> bool: return gate.is_open, 10.0), "with it, it opens: %s" % _button(mine))
	_bot._key("use", false)

# ---- the cab -----------------------------------------------------------

func _cab() -> void:
	var room := _find("Puzzle_switchyard") as PuzzleRoom
	_player.place(Transform3D(room.global_basis, room.to_global(Vector3(0.5 if host else -0.5, 0.2, 1.6))))
	_good(await _until(func() -> bool: return room.built() and room.get_child(0) is SwitchyardPuzzle, 20.0), "the yard is there")
	var yard := (room.get_child(0) as SwitchyardPuzzle).yard
	if not _good(yard != null and not yard.one, "it is laid out for two"):
		return
	var lever: Handle = yard._drive[1]
	_player.place(Transform3D(yard.engine().global_basis, yard.engine().to_global(Vector3(0.42, EngineYard.DECK + 0.1, 0.1) if not host else Vector3(0.5, 0.2, 1.4))))
	await _secs(1.0)
	await _meet("at the engine")
	if host:
		await _grip(lever, func() -> bool: return false, 2.0)
		_good(_player.interact.target == lever and lever.prompt(_player) == "Climb into the cab", "from the ground it says: %s" % lever.prompt(_player))
		_good(lever.holder == null and yard.hands("East") == 0, "and cannot be held")
		_note("tried")
		_good(await _ticks_until(func() -> bool: return yard.way == 1, 20.0), "the other drives all the same")
		_bot._key("use", false)
	else:
		await _ticks_until(func() -> bool: return _noted("tried"), 20.0)
		_good(await _grip(lever, func() -> bool: return yard.way == 1, 8.0), "it is driven from the cab: %s, %s" % [lever.prompt(_player), _button(lever)])
		_bot._key("use", false)
	await _meet("driven")
	await _secs(3.0)

# ---- who hides there ---------------------------------------------------

func _knock() -> void:
	var man := _find("Anselm") as Anselm
	if host:
		Game.set_flag(&"l2_store_quiet")
	var knock := man._knock.use_point()
	_put(Vector3(knock.x + (0.8 if host else 0.0), 0.3, knock.z - (1.6 if host else 1.0)))
	await _secs(1.0)
	await _meet("at the boards")
	if not host:
		_good(await _press(knock, func() -> bool: return _noted("heard"), 0.0), "the guest knocks")
	else:
		_good(await _ticks_until(func() -> bool: return not man._knock.enabled or bool(Game.flag(Anselm.OPENED)), 30.0), "somebody opens")
		_note("heard")
	_good(await _ticks_until(func() -> bool: return not is_instance_valid(man._wall), 30.0), "the boards are down")
	await _secs(1.0)
	_good(_no_sign(man) and man.in_the_way(), "their sign too, and he sits there, solid")
	_good(await _ticks_until(func() -> bool: return man._figure.talk_point.enabled, 5.0) and not man._knock.enabled and not man._ask.enabled, "there is somebody to talk to, and nothing left to knock at")

func _no_sign(man: Anselm) -> bool:
	return not man._sign.is_visible_in_tree() or man._sign.get_parent_node_3d().position.y < 0.6

## After everything has been loaded once more.
func _ask() -> void:
	var man := _find("Anselm") as Anselm
	_good(_no_sign(man) and man.in_the_way(), "no sign without its boards, and he is solid")
	var talk := man._figure.talk_point
	_good(await _ticks_until(func() -> bool: return talk.enabled, 5.0) and not (is_instance_valid(man._wall) and man._wall.is_inside_tree()) and not man._ask.enabled, "after a load the boards are still down")
	var heard: Array[StringName] = []
	Story.line_started.connect(func(id: StringName) -> void: heard.append(id))
	var to := man._ask.use_point()
	_put(Vector3(to.x + (0.7 if host else 0.0), 0.3, to.z - 1.3))
	await _secs(1.0)
	await _meet("before him")
	if not host:
		_good(await _press(to, func() -> bool: return &"ans_08" in heard, 0.0), "the guest talks to him")
	_good(await _ticks_until(func() -> bool: return &"ans_09" in heard, 15.0) and heard[0] == &"ans_08" and man._figure.gaze != null, "both hear who he is, and he looks up: %s" % [heard])
	_good(await _ticks_until(func() -> bool: return man._ask.enabled and not talk.enabled, 15.0), "then he can be told")
	var had := _supplies(to)
	await _meet("he has spoken")
	if host:
		_good(await _press(to, func() -> bool: return bool(Game.flag(Anselm.SAVED)), 0.0), "the host tells him")
	_good(await _ticks_until(func() -> bool: return &"ans_12" in heard, 15.0) and bool(Game.flag(Anselm.SAVED)), "both hear his answer: %s" % [heard])
	await _secs(1.0)
	await _his_presents(had, _supplies(to))
	_good(await _ticks_until(func() -> bool: return talk.enabled and not man._figure.speaking(), 15.0) and man._figure.visible and man._figure.body.playing() == &"work", "he finishes his row, and is still somebody to talk to")
	await _meet("he has been told")
	if not host:
		_good(await _press(to, func() -> bool: return &"ans_10" in heard, 0.0), "the guest talks to him once more")
	_good(await _ticks_until(func() -> bool: return &"ans_10" in heard, 15.0) and heard.size() == 5, "and both hear it, each line once: %s" % [heard])
	_good(await _ticks_until(func() -> bool: return not talk.enabled, 15.0), "then he has said it all")
	await _meet("he has said it all")
	if host:
		(_player as CoopPlayer).safe = _player.global_position
	await _away_and_back()
	man = _find("Anselm") as Anselm
	_good(man._figure.visible and man._figure.body.playing() == &"work" and not man._ask.enabled, "whoever comes in now finds him on his crate too")
	_put(Vector3(to.x + (0.7 if host else 0.0), 0.3, to.z - 1.3))
	await _meet("both see him")
	# One goes: the other still looks at him
	var away := Vector3(to.x, 0.3, to.z - 9.0)
	if host:
		_put(away)
	var looked := func() -> void: _look(away + Vector3.FORWARD * 5.0 if host else to)
	for i in 180:
		looked.call()
		await get_tree().physics_frame
	_good(man._figure.visible, "he does not go while one of them looks")
	await _meet("one is away")
	if not host:
		_put(away + Vector3(0.7, 0, 0))
	_good(await _ticks_until(func() -> bool:
		_look(away + Vector3.FORWARD * 5.0)
		return not man._figure.visible, 8.0), "and then he is gone, for both")
	await _meet("gone")
	await _secs(0.5)
	_good(not man.in_the_way(), "body and all")
	if is_instance_valid(man._wall):
		man._wall.free()

func _before_him(man: Anselm) -> Vector3:
	var to := man._ask.use_point()
	_put(Vector3(to.x + (0.48 if host else -0.48), 0.3, to.z - 1.6))
	return to

## Broken off for one is broken off for both, voice and mouth; and told by both at once he gives his things once.
func _cut() -> void:
	var man := _find("Anselm") as Anselm
	var talk := man._figure.talk_point
	var heard: Array[StringName] = []
	Story.line_started.connect(func(id: StringName) -> void: heard.append(id))
	var to := _before_him(man)
	await _secs(1.0)
	for turn: String in ["a fight", "walking off"]:
		heard.clear()
		await _meet("before " + turn)
		if host:
			talk.use(_player)
		_good(await _ticks_until(func() -> bool: return man._figure.speaking() or Chat.busy() and Chat.current.speaking(), 5.0), "he speaks")
		await _secs(0.5)
		if host and turn == "a fight":
			Game.enter_combat(self)
			await _secs(0.2)
			Game.leave_combat(self)
		elif host:
			_put(Vector3(to.x, 0.3, to.z - 9.0))
		await _secs(0.8)
		var lips := man._figure.find_child("Lips", true, false) as Lips
		_good(not Story._voice.playing and not man._figure.speaking() and lips and lips._track.is_empty() and lips._was[0] < 0.1, "%s silences him for both, and his mouth is shut" % turn)
		await _secs(1.5)
		_before_him(man)
		await _secs(0.5)
	# What somebody has started meanwhile goes on, for both
	if host:
		Game.set_flag(&"chat_anselm_store", 0)
	await _secs(0.5)
	await _meet("before a recording")
	if host:
		talk.use(_player)
	_good(await _ticks_until(func() -> bool: return man._figure.speaking() or Chat.busy() and Chat.current.speaking(), 5.0), "he speaks")
	var tape := _level.find_children("*", "LogEntry", true, false).filter(func(l: LogEntry) -> bool: return Story.voice_length(l.recording, "") > 6.0)[0] as LogEntry
	if host:
		Story.recording(tape.recording)
	await _secs(1.0)
	if host:
		_put(Vector3(to.x, 0.3, to.z - 9.0))
	await _secs(1.5)
	_good(not Chat.busy() and Story._voice.playing and Story.playing_recording() == tape.recording, "%s goes on for both when one walks off" % tape.recording)
	if host:
		Story.stop_recording()
		Game.set_flag(&"chat_anselm_store", 1)
	else:
		Story.stop()
	_before_him(man)
	_good(await _ticks_until(func() -> bool: return man._ask.enabled, 15.0), "then he can be told")
	var given := _count_drops()
	heard.clear()
	if host:
		# In the very moment in which the guest's press comes in
		man._ask.used.connect(func(who: Player) -> void:
			if who != _player:
				man._ask.use(_player))
	await _meet("both before him")
	if not host:
		Coop.people.use(man._ask)
	_good(await _ticks_until(func() -> bool: return given[0] >= 4, 20.0), "he gives his things")
	await _secs(3.0)
	_good(given[0] == 4 and heard == ([&"ans_11", &"ans_12"] as Array[StringName]), "once, though both told him: %d, %s" % [given[0], heard])

## As they come: some lie at one's feet and are taken at once.
func _count_drops() -> Array:
	var given := [0]
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Pickup and n.dropped:
			given[0] += 1)
	return given

## The guest tells him, and leaves the game while Marlow is still speaking.
func _quits() -> void:
	var man := _find("Anselm") as Anselm
	_before_him(man)
	if host:
		Game.set_flag(&"chat_anselm_store", 1)
	_good(await _ticks_until(func() -> bool: return man._ask.enabled, 8.0), "he can be told")
	var given := _count_drops()
	await _secs(0.5)
	await _meet("before him")
	if not host:
		Coop.people.use(man._ask)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(Anselm.SAVED)), 6.0), "the guest tells him")
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		await _secs(1.5)
		_good(given[0] == 4 and man._leaving, "he gives his things all the same: %d" % given[0])
		_put(man.to_global(Vector3(0, 0.1, -9.0)))
		_good(await _ticks_until(func() -> bool:
			_look(man.to_global(Vector3(0, 1.0, -14.0)))
			return not man._figure.visible, 8.0), "and goes")
		_good(await _until(_both, 90.0), "the guest is back")
		return
	Coop.leave()
	await get_tree().create_timer(12.0).timeout
	_good(await _join(port), "the guest is let in again")
	_good(await _until(_both, 90.0), "and is in the level")
	_take_over()
	_hands(false)
	await _secs(1.5)

# ---- a fall ------------------------------------------------------------

func _bore() -> void:
	helping = true
	_put(Vector3(-3.4 if host else 3.4, 0.3, 21.0))
	await _secs(1.5)
	_player.invulnerable = false
	for turn in 2:
		_player.health = 20.0
		# The last firm floor was a shelf far down
		var shelf := Vector3(3.0, -20.0, 8.0)
		(_player as CoopPlayer).safe = shelf
		_put(shelf)
		(_player as CoopPlayer).safe = shelf
		await _secs(2.0)
		_good(_player.alive and _player.global_position.y > -1.0, "a fall with 20 left ends on the edge: at %s with %d" % [_here(), _player.health])
	_player.health = 100.0
	_player.invulnerable = true
	helping = false

# ---- the lift, with one of them on the floor -----------------------------

## Both are on the platform, but one has fallen: down, up and the last ride wait until they are on their feet.
func _fallen() -> void:
	helping = true
	var lift: WorkingsLift = _level.lift
	var ways: LiftWays = _level.get("_ways")
	for ride: String in ["down", "up", "last"]:
		var from := 0 if ride == "down" else 1
		if host:
			Game.set_flag(&"l2_power")
			lift.load_state(from)
			_level.lever.enabled = true
			_level.foreman_fight.done = ride == "last"
		await _ticks_until(func() -> bool: return lift.stop == from and absf(lift.position.y - WorkingsLift.STOPS[from]) < 0.1, 5.0)
		# Put there too early, before the lift has come on this machine, one is taken for fallen. And whoever has just got up cannot be hurt for two seconds
		for turn in 4:
			if not lift.carries(_player):
				_put(Vector3(1.0 if host else -1.0, WorkingsLift.STOPS[from] + 0.1, 0.6))
			await _secs(0.8)
		await _meet("aboard " + ride)
		if not host:
			_player.invulnerable = false
			_player.health = 20.0
			_player.take_hit(Hit.make(900.0, &"bullet", _player, _player.global_position + Vector3.UP, Vector3.UP))
		_good(await _ticks_until(func() -> bool: return not Coop.all_up(), 5.0), "%s: one has fallen on the lift" % ride)
		await _secs(0.3)
		if host:
			var use: Interactable = ways.up if ride == "up" else _level.lever
			_good(lift.carries(Coop.partner_of(_player)) and use.enabled, "%s: both are on it: the other at %s, the lift at %.1f, enabled %s" % [ride, Coop.partner_of(_player).global_position.snapped(Vector3.ONE * 0.1), lift.position.y, use.enabled])
			_good(use.prompt(_player).ends_with(Coop.wait_for_them()), "%s: it says: %s" % [ride, use.prompt(_player)])
			use.use(_player)
			await _secs(0.5)
			_good(lift.stop == from and not lift.moving, "%s: it does not leave with them" % ride)
			lift.moving = false
		await _meet("tried " + ride)
		if not host:
			(_player as CoopPlayer).get_up()
			_player.health = 100.0
			_player.invulnerable = true
		_good(await _ticks_until(func() -> bool: return Coop.all_up(), 5.0), "%s: on their feet again" % ride)
	if host:
		_level.foreman_fight.done = false
		lift.load_state(0)
	helping = false
	_put(Vector3(1.0 if host else -1.0, 0.1, 8.0))
	await _secs(1.0)

# ---- the last fight, twice ---------------------------------------------

func _down_there() -> void:
	_good(await _ticks_until(func() -> bool: return _level.lift.stop == 1 and _player.global_position.y < -30.0, 10.0), "on the lift floor, at %s" % _here())

func _foreman() -> void:
	helping = true
	if host:
		for id: String in ["l2_power", "l2_met_foreman"]:
			Game.set_flag(id)
		_level.lift.load_state(1)
	await _secs(0.5)
	_put(Vector3(0.6 if host else -0.6, -35.9, 1.0))
	await _down_there()
	await _meet("down there")
	if host:
		_level.get_node(^"Play/CheckFloor").activate()
	for again in 2:
		var fight: EncounterZone = _level.foreman_fight
		_put(Vector3(1.0 if host else -1.0, -35.9, 8.0))
		if host:
			_good(await _ticks_until(func() -> bool: return fight.running, 8.0), "the fight begins, turn %d" % again)
		var there := func() -> bool: return get_tree().get_nodes_in_group(&"enemy").any(func(e: Enemy) -> bool: return e is Boss and e.alive and e.is_visible_in_tree())
		_good(await _ticks_until(there, 8.0), "he is there, turn %d" % again)
		await _secs(1.0)
		await _meet("fight %d" % again)
		if again == 1:
			break
		var before := _level.get_instance_id()
		_player.invulnerable = false
		_player.take_hit(Hit.make(900.0, &"bullet", _player, _player.global_position + Vector3.UP, Vector3.UP))
		_good(await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level.get_instance_id() != before and _both(), 90.0), "both down: they are put back")
		_take_over()
		_hands(false)
		await _secs(2.0)
		await _down_there()
		await _meet("back")
	if host:
		for i in 40:
			for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
				if e.alive:
					e.take_hit(Hit.make(900.0, &"bullet", _player, e.aim_point(), Vector3.UP))
			await _secs(0.5)
			if _level.foreman_fight.done:
				break
		_good(_level.foreman_fight.done, "he can be beaten")
	_good(await _ticks_until(func() -> bool: return _level.lever.enabled, 8.0), "and the lift goes on")
	helping = false

# ---- coming in anew ----------------------------------------------------

## The guest leaves the game and joins it again.
func _away_and_back() -> void:
	if host:
		_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
		_good(await _until(_both, 90.0), "and is back")
		return
	await _secs(1.0)
	Coop.leave()
	await get_tree().create_timer(2.0).timeout
	_good(await _join(port), "the guest is let in again")
	_good(await _until(_both, 90.0), "and is in the level")
	_take_over()
	_hands(false)
	await _secs(1.5)

## What this one carries, and what has been dropped near there and still lies.
func _supplies(at: Vector3) -> Dictionary:
	var l := Game.loadout
	var out := {mine = {amber = l.amber, injector = l.injectors, shells = int(l.reserve.get(&"shells", 0)), rivets = int(l.reserve.get(&"rivets", 0))},
		lies = {amber = 0, injector = 0, shells = 0, rivets = 0}}
	for p: Pickup in Game.level.find_children("*", "Pickup", true, false):
		if p.dropped and not p.is_queued_for_deletion() and out.lies.has(p.kind) and p.global_position.distance_to(at) < 4.0:
			out.lies[p.kind] += p.left if p.left > 0 else p.amount
	return out

## They fall where the two stand, and may be taken before anybody has counted them. Amber goes to both, the rest to whoever takes it.
func _his_presents(had: Dictionary, now: Dictionary) -> void:
	var took := {}
	var lie := {}
	for kind: String in PRESENTS:
		took[kind] = now.mine[kind] - had.mine[kind]
		lie[kind] = now.lies[kind] - had.lies[kind]
	var theirs: Variant = await _swap("his presents", took)
	_good(theirs is Dictionary and PRESENTS.keys().all(func(kind: String) -> bool:
		return lie[kind] + took[kind] + (0 if kind == "amber" else theirs[kind]) == PRESENTS[kind]),
		"and all his presents are there: %s lie before him, this one took %s, the other %s" % [lie, took, theirs])

## The host stands on the lift, down there, and has not left it since the yard.
func _rejoin() -> void:
	if host:
		_level.foreman_fight.load_state(true)
		_level.lift.load_state(1)
		(_player as CoopPlayer).safe = Vector3(0.6, 0.0, 6.0)
		_put(Vector3(0.6, -35.9, 1.0))
	await _away_and_back()
	if not host:
		_good(_player.global_position.y < -34.0, "beside the host, at %s" % _here())
	var ways: LiftWays = Game.level.get("_ways")
	var mine := [ways.up.enabled, ways.calls[0].enabled, ways.calls[1].enabled]
	_good(await _swap("controls", mine) == mine and mine[0], "the lift's controls answer both alike: %s" % [mine])
	var man := Game.level.find_child("Anselm", true, false) as Anselm
	_good(not man._figure.visible and not man.in_the_way() and _no_sign(man) and bool(Game.flag(Anselm.SAVED)), "Anselm has gone to the Kettle, for both")

## Let in while the other rides the lift: onto the landing, not into the shaft. Up from far below, then down.
func _midride() -> void:
	for up: bool in [true, false]:
		_level = Game.level
		_player = _level.player
		var lift: WorkingsLift = _level.lift
		var ways: LiftWays = _level.get("_ways")
		if host:
			_level.foreman_fight.load_state(true)
			lift.moving = false
			lift.load_state(int(up))
		await _secs(1.0)
		_put(Vector3(0.6 if host else -0.6, WorkingsLift.STOPS[int(up)] + 0.1, 0.9))
		await _secs(1.5)
		if host:
			_good(await _until(func() -> bool: return Coop.link.other == 0, 20.0), "the guest has gone")
			if up:
				ways.up.use(_player)
			else:
				_level.lever.use(_player)
			await _until(func() -> bool: return lift.position.y > -28.0 if up else lift.position.y < -11.5, 30.0)
			# It stands until the other has loaded, then goes on at its pace
			lift.set_physics_process(false)
			# Already in when this is looked at, if the news of both come at once
			await _until(func() -> bool: return Coop.tale._wants_in == Coop.tale.epoch or _both.call(), 60.0)
			lift.set_physics_process(true)
			_good(await _until(_both, 90.0), "and is back, the lift at %.1f" % lift.position.y)
			await _secs(8.0)
		else:
			Coop.leave()
			await get_tree().create_timer(7.0).timeout
			_good(await _join(port), "the guest is let in again")
			_good(await _until(_both, 90.0), "and is in the level")
			_level = Game.level
			_player = _level.player
			_take_over()
			_hands(false)
			var before := _player.health
			await _secs(8.0)
			ways = _level.get("_ways")
			_good(_player.is_on_floor() and _player.health >= before and before > 90.0, "unhurt and on firm ground, at %s, health %d" % [_here(), _player.health])
			_good(await _until(func() -> bool: return ways.up.enabled or ways.calls[0].enabled or ways.calls[1].enabled, 15.0), "with something to press once the lift stands")
		await _meet("rode up" if up else "rode down")
