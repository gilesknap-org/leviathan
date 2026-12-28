extends "res://levels/heights/test/pair_day.gd"
# Two games take the Workings together, from the balcony to the bottom of the shaft, with keys and mouse only. What two do in one
# place (the hoist, the Switchyard, the culvert's gate) is played by pair_rooms.gd, from where they have walked to.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l2_workings/test/pair_shift.gd delay=40 loss=2 most=1800 rooms=0-99
#   rooms=<from>-<to>[+calm][+swap][+seed3][+tries9]

const Legs := preload("res://levels/l2_workings/test/legs.gd")
const Rooms := preload("res://levels/l2_workings/test/pair_rooms.gd")
const RoomRig := preload("res://levels/induction/tests/rig.gd")

const SHIFT := [
	["balcony", "go", Vector3(-11.3, 12, -11.3), ""],
	["path", "go", Vector3(-37, 7.8, 0), ""],
	["yard", "go", Vector3(0, 0, 28), ""],
	["over the yard", "go", Vector3(0, 0, 30), ""],
	["office", "go", Vector3(-6, 0, 43), ""],
	["breacher", "take", Vector3(44.4, 0, 18.2), "Breacher"],
	["pit", "go", Vector3(64, -2, -6), ""],
	["pit won", "clear", Vector3(64, -2, -4), "FightPit"],
	["bench", "go", Vector3(78, 1, 0), ""],
	["terrace", "go", Vector3(66, 4.5, -22), ""],
	["terrace won", "clear", Vector3(66, 4.5, -20), "FightTerrace"],
	["fuse east", "take", Vector3(85, 4.5, -21), "FuseEast"],
	["east way out", "go", Vector3(43.4, 6, -18), ""],
	["east boards", "go", Vector3(18.6, 9.8, -1), ""],
	["yard again", "go", Vector3(3.4, 0, 24), ""],
	["fit 1", "flag", Vector3(3.4, 0, 23.6), "FuseBoardUse", &"l2_fitted_east"],
	["timber in", "go", Vector3(-38, 0, 36), ""],
	["store", "go", Vector3(-71, 0, 34), ""],
	["store won", "clear", Vector3(-71, 0, 34), "FightStoreHall"],
	["hoist", "do", [Vector3(-67.7, 0, 40.2), Vector3(-64.4, 0, 37.6)], "_together", "_store"],
	["upper", "go", Vector3(-50, 5.4, 28), ""],
	["fuse timber", "take", Vector3(-38.2, 5.4, 35.6), "FuseTimber"],
	["grapple", "take", Vector3(-44.6, 6.5, 14.8), "GrappleTimber"],
	["west boards", "go", Vector3(-18.4, 4.6, -0.4), ""],
	["yard west", "go", Vector3(-12, 0, 24), ""],
	["fit 2", "flag", Vector3(3.4, 0, 23.6), "FuseBoardUse", &"l2_fitted_timber"],
	["yard won again", "clear", Vector3(0, 0, 30), "FightYard2"],
	["switchyard", "do", [Vector3(37.2, 0, 47), Vector3(36.4, 0, 46)], "_together", "_yard"],
	["landing", "go", Vector3(20, -8.8, 69), ""],
	["tank", "go", Vector3(0, -10.2, 82), ""],
	["settling", "go", Vector3(31, -10.2, 90), ""],
	["pump house", "go", Vector3(18, -8.8, 83), ""],
	["fuse sump", "take", Vector3(12.2, -8.8, 82), "FuseSump"],
	["pump won", "clear", Vector3(16, -8.8, 84), "FightPump"],
	["culvert", "go", Vector3(-8, -9.6, 50), ""],
	["gate", "do", [Vector3(-3.8, -9.6, 24.7), Vector3(-2.7, -9.6, 25.0)], "_together", "_culvert"],
	["ledge", "go", Vector3(-4, -9.6, 19.5), ""],
	["stair", "go", Vector3(17.8, 0, 12.2), ""],
	["fit 3", "flag", Vector3(3.4, 0, 23.6), "FuseBoardUse", &"l2_power"],
	["lift", "do", Vector3(0, 0, 4.6), "_ride", 1],
	["the Foreman", "do", Vector3(0, -36, 9.5), "_foreman"],
	["down", "do", Vector3(0, -36, 4.6), "_ride", 2],
]
const FOUGHT_BY := {FightPath = 2, FightYard1 = 4, FightStore = 6, FightPit = 8, FightTerrace = 11, FightCut = 12, FightTimber1 = 17, FightSpitter = 17, FightStoreHall = 19,
	FightStalker = 21, FightTimberOut = 22, FightYard2 = 27, FightWarden = 31, FightPump = 34, FightCulvert = 35}
const FLAGS_BY := {l2_fuse_east = 12, l2_fitted_east = 16, l2_store_quiet = 19, l2_fuse_timber = 22, l2_fitted_timber = 26, puzzle_switchyard = 28, l2_tank_seen = 30, l2_pump_seen = 32,
	l2_fuse_sump = 33, l2_culvert = 36, l2_power = 39}

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var words := args[2].split("+")
	var from := int(words[0].get_slice("-", 0))
	var to := int(words[0].get_slice("-", 1))
	swapped = int("swap" in words)
	trace = "trace" in words
	calm = "calm" in words
	for w in words:
		if w.begins_with("seed"):
			number = int(w.trim_prefix("seed"))
		elif w.begins_with("tries"):
			most_retries = int(w.trim_prefix("tries"))
	seed(number * 2 + int(host))
	Settings.volatile = true
	steps = SHIFT
	patience = 30.0
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.loadout.reserve = {rivets = 48}
		if from > 5:
			Game.loadout.give_weapon(&"breacher")
			Game.loadout.reserve = {rivets = 48, shells = 8}
		if from > 22:
			Game.loadout.give_weapon(&"grapple")
		for id: String in FLAGS_BY:
			if from >= FLAGS_BY[id]:
				Game.set_flag(StringName(id))
		# A fuse that is out and not in the board yet is in somebody's hands
		if ["east", "timber", "sump"].any(func(id: String) -> bool: return Game.flag("l2_fuse_" + id) and not Game.flag("l2_fitted_" + id)) and not Game.flag(&"l2_power"):
			Game.set_flag(&"l2_carrying")
		Game.start_level(&"l2_workings")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"l2_workings" and not Story.in_cutscene, 120.0), "both are in the Workings"):
		return
	Game.entering.connect(func(_id: StringName) -> void: dead = not leaving)
	Game.checkpoint_reached.connect(func() -> void:
		if Game.checkpoint_id and not reached.has(Game.checkpoint_id):
			reached[Game.checkpoint_id] = at_step
		if is_instance_valid(_player):
			_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	_take_over()
	reached = {"": from}
	at_step = from
	if from > 0:
		if host:
			for id: String in FOUGHT_BY:
				if from >= FOUGHT_BY[id]:
					(_find(id) as EncounterZone).load_state(true)
		var at: Variant = steps[from - 1][2]
		_player.global_position = (at if at is Vector3 else at[int(not host)]) + Vector3(0.4 if host else -0.4, 0.3, 0)
	for i in 60:
		await get_tree().physics_frame
	await _meet("start")
	await _all_steps(mini(to, steps.size() - 2))
	if to < steps.size() - 1 or at_step != steps.size() - 1:
		return
	leaving = true
	_bot.set_physics_process(true)
	await _step(steps[-1])

func _base(what: String) -> String:
	return folder.path_join(("note_%d_%s" % [retries, what]).validate_filename().replace(" ", "_") + ".")

## The bot of this level's own walk, which jumps gaps and climbs out from among crates.
func _take_over() -> void:
	super()
	_bot.free()
	_bot = Legs.new()
	_bot.setup(_player, &"competent", number * 2 + int(host) + retries * 10)
	add_child(_bot)
	_bot.set_physics_process(false)

## By the fuse board and not on top of the things beside it, from where nobody reaches it: down on the yard's side, and there once more.
func _walk(goal: Vector3, title: String, within := REACH) -> void:
	await super(goal, title, within)
	for i in 3:
		if dead or not title.begins_with("fit ") or _player.global_position.y - goal.y < 1.0:
			return
		_say("   stands on something at %s; down again" % _here())
		await super(goal + Vector3(0, 0, 3.5), title, 1.5)
		await super(goal, title, within)

## Out of two places a person gets out of in other ways than on foot. On the rock wall of the Bore: a person goes on over the edge, and the level puts them back up.
func _climb_out(goal: Vector3, title: String) -> bool:
	var at := _player.global_position
	# Fell off the deck of the Timber Store, where two have no stair. The other hauls them up, or the hoist is worked again when both
	# are down: pair_rooms.gd plays that, rooms=store+store
	if at.x < -45.0 and at.y < PairStore.DECK - 1.0 and goal.y > PairStore.DECK - 1.0:
		_say("   fell off the deck at %s; put back up" % _here())
		_player.global_position = Vector3(-63.1, 5.6, 36.7 if host else 38.0)
		return true
	var ground := NavigationServer3D.map_get_closest_point(_level.get_world_3d().navigation_map, at)
	if at.y > -3.0 or at.y < -9.0 or Vector2(at.x, at.z).length() > 22.0 or goal.y < -3.0 or ground.distance_to(at) < 0.7:
		return await super(goal, title)
	_say("   slid off to %s; on over the edge" % _here())
	_bot.careful = 0.0
	_bot.straight = Vector3(0, at.y, 0)
	await _ticks_until(func() -> bool: return _player.global_position.y > -1.0, 8.0)
	_bot.straight = Vector3.INF
	_bot.careful = 25.0
	return _player.global_position.y > -1.0

## What two do in one place: the host's hands and the guest's, from one plan.
func _together(s: Array) -> void:
	var part: String = s[4]
	await _walk(s[2][int(not host)], s[0], 0.8)
	_hands(false)
	await _meet(part + " begins")
	var rig: Node = RoomRig.new()
	rig.name = "Rig"
	_level.add_child(rig)
	await _meet(part + " rig")
	if host:
		var rooms := Rooms.new()
		add_child(rooms)
		rooms.set_process(false)
		rooms.on_foot = true
		rooms.level = _level
		rooms.me = _player
		rooms.far = Rooms.FarPilot.new()
		rooms.far.player = _pal()
		rooms.far.rig = rig
		rig.far = rooms.far
		_level.add_child(rooms.far)
		rooms.plays.level = _level
		rooms.plays.room = _level
		rooms.plays.a = rig.pilot
		rooms.plays.b = rooms.far
		rooms.plays.lag = 15
		await rooms.call(part)
		for text in rooms.plays.log_:
			stuck += 1
			_good(false, "%s: %s" % [s[0], text])
		rooms.plays.a.rest()
		rooms.plays.b.rest()
		CoopLine.current.ask(&"stow", 0)
		await _ticks_until(func() -> bool: return false, 0.5)
		_note(part + " over")
		rooms.queue_free()
	else:
		await _ticks_until(func() -> bool: return _noted(part + " over"), 400.0)
	await _ticks_until(func() -> bool: return false, 0.5)
	if host:
		rig.far.queue_free()
	rig.queue_free()
	_hands(true)

func _ride(s: Array) -> void:
	var lift := _level.get_node(^"Play/Lift") as WorkingsLift
	var lever := _find("LiftLever") as Interactable
	# Both have died down there and were put back where it stands: it is no use to look for it in the yard
	if lift.stop >= s[4]:
		return
	for turn in 4:
		await _walk(s[2] + Vector3(0.6 if host else -0.6, 0, 0), s[0], 0.7)
		await _straight_to(Vector3(0.9 if _my_turn() else -0.9, s[2].y, 0.9))
		await _meet("on the lift %d %d" % [s[4], turn])
		if _my_turn():
			_good(await _press(lever.use_point(), func() -> bool: return lift.moving or lift.stop == s[4], lever.hold_time), "the lever is pulled: %s" % lever.prompt(_player))
			_bot.release_all()
		await _ticks_until(func() -> bool: return lift.stop == s[4], 6.0)
		await _ticks_until(func() -> bool: return _level.finished or not lift.moving and (host or absf(lift.global_position.y - WorkingsLift.STOPS[lift.stop]) < 0.1), 90.0)
		# Each takes the same two answers, so that nobody tries again alone: 2 the level is over, 1 rode along, 0 did not
		var mine := 2 if _level.finished else int(lift.stop == s[4] and absf(_player.global_position.y - lift.global_position.y) < 3.0)
		var theirs: Variant = await _swap("rode %d %d" % [s[4], turn], mine)
		if theirs == null or maxi(mine, theirs) == 2:
			await _ticks_until(func() -> bool: return _level.finished, 30.0)
			break
		if mine and theirs:
			break
	# The level is over while it is still on its way to the bottom, for each at its own moment, and whoever is done stands still
	var under := WorkingsLift.STOPS[s[4]] if not _level.finished else WorkingsLift.STOPS[s[4] - 1] - 5.0
	if not _good((lift.stop == s[4] or _level.finished) and _pal().global_position.y < under + 4.0, "it takes both down: at %s, %s" % [_here(), _pal().global_position]):
		stuck += 1
	if s[4] == 2:
		_good(await _until(func() -> bool: return _level.finished and _level.hud._open is Summary, 90.0), "both see how it went")
		_note("summary")
		await _until(func() -> bool: return _noted("summary"), 30.0)

func _foreman(s: Array) -> void:
	var fight := _find("FightForeman") as EncounterZone
	await _straight_to(Vector3(0.8 if host else -0.8, -36, 4.8))
	_hands(true)
	var time := 0.0
	while not fight.done and time < 480.0 and not dead:
		_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else (_nearest_foe(s[2]) if fight.running else s[2])
		await _tick()
		time += 1.0 / 60.0
		if fmod(time, 30.0) < 1.0 / 60.0:
			var boss: Variant = Game.boss
			_say("   %3.0f s: %s, he has %d" % [time, _state(), boss.health if is_instance_valid(boss) else -1])
		if int(Game.loadout.reserve.get("rivets", 0)) < 8 and not is_instance_valid(_bot._target):
			await _gather()
	if not _good(fight.done, "the Foreman is beaten after %.0f s" % time):
		stuck += 1
	await _ticks_until(func() -> bool: return not Story.in_cutscene and _player.controlled, 60.0)
