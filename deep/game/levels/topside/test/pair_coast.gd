extends "res://levels/topside/test/pair_top.gd"
# Two games take Topside together, from the beach to the way down, with keys and mouse only: every fight, the lamp room, the mast.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/topside/test/pair_coast.gd delay=40 loss=2 most=1800 rooms=coast
#     [+calm][+swap][+seed3][+tries9][+trace]   calm: neither can be hurt; swap: each does what the other did

const Coast := preload("res://levels/topside/test/walk_stage.gd")

const WAY := [
	["the smoke", "go", Vector3(100, 3, -10), ""],
	["rope", "do", Vector3(100, 3, -10), "_fetch"],
	["the road", "go", Vector3(64, 14, 4), ""],
	["lamp foot", "go", Vector3(61, 21, -86), ""],
	["gallery", "go", Vector3(62.2, 41.6, -91.0), ""],
	["the lens", "do", Vector3(60, 41.6, -90.3), "_lamp_room"],
	["rig edge", "go", Vector3(-44, 28, 82), ""],
	["the drill won", "clear", Vector3(-55, 28, 70), "RigFight"],
	["the drill", "flag", Vector3(-53, 29, 67.6), "DrillStop", &"topside_drill"],
	["the saddle won", "clear", Vector3(-31, 42, 11), "BiscuitFight"],
	["the mast", "do", Vector3(-28.3, 43.9, 11.4), "_lift_it"],
	["the lip", "go", Vector3(-13.5, 50, 18.5), ""],
	["down", "do", Vector3(-0.9, 45, 17.4), "_go_down"],
]

## The legs of the one-player run, at this one's pace: they wait while somebody is down, and help.
class Legs extends Coast:
	var pair: Node

	func _tick() -> void:
		await pair._tick()
		clock = pair.clock
		_mind_the_time()

	func _say(text: String) -> void:
		pair._say(text)

	func _help(goal: Vector3, title: String) -> void:
		pair.stuck += 1
		super(goal, title)

var _legs: Legs

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var words := args[2].split("+")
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
	steps = WAY.duplicate()
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.start_level(&"topside")
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == &"topside" and Coop.tale.begun() and not Story.in_cutscene, 160.0), "both are on the island"):
		return
	Game.entering.connect(func(_id: StringName) -> void: dead = true)
	Game.checkpoint_reached.connect(func() -> void:
		if Game.checkpoint_id and not reached.has(Game.checkpoint_id):
			reached[Game.checkpoint_id] = at_step
		if is_instance_valid(_player):
			_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void: _say("flag %s" % id))
	_take_over()
	reached = {"": 0}
	for i in 60:
		await get_tree().physics_frame
	await _meet("start")
	await _all_steps(99)

func _take_over() -> void:
	super()
	_bot.free()
	_bot = Coast.Climber.new()
	_bot.setup(_player, &"competent", number * 2 + int(host) + retries * 10)
	add_child(_bot)
	_bot.set_physics_process(false)
	if is_instance_valid(_legs):
		_legs.free()
	_legs = Legs.new()
	_legs.pair = self
	_legs._level = _level
	_legs._player = _player
	_legs._bot = _bot
	add_child(_legs)

func _base(what: String) -> String:
	return folder.path_join(("note_%d_%s" % [retries, what]).validate_filename().replace(" ", "_") + ".")

func _walk(goal: Vector3, title: String, within := REACH) -> void:
	_legs.dead = false
	await _legs._walk(goal, title, within)

func _the_end() -> void:
	_note("seen it end")
	await _until(func() -> bool: return _noted("seen it end"), 30.0)

# ---- what takes two, or only one of them -------------------------------

func _fetch(s: Array) -> void:
	if _my_turn() and not Game.flag(&"topside_rope"):
		await _use(["rope", "take", Vector3.INF, "Rope"])
	else:
		await _walk(s[2], s[0], 3.0)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"topside_rope")), 60.0), "the rope is with them")

## In at the door on foot. One has the cord and the slats, the other the prisms.
func _lamp_room(s: Array) -> void:
	var room := _find("Puzzle_lens") as PuzzleRoom
	await _meet("up at the lamp")
	# The door is narrow
	if _my_turn():
		await _ticks_until(func() -> bool: return _noted("inside"), 40.0)
	await _walk(s[2], s[0], 0.5)
	_good(await _until(func() -> bool: return room.built() and room.get_child(0) is LensPuzzle, 20.0), "the room is there")
	var p := room.get_child(0) as LensPuzzle
	var hands := Coast.RoomHands.new()
	add_child(hands)
	hands.setup(_player, p, false)
	_hands(false)
	var inside := [Vector3(0, 0, -1.2)] + ([Vector3(1.7, 0, -3.0), Vector3(1.7, 0, -5.8)] if _my_turn() else [Vector3(-2.2, 0, -2.6), Vector3(-3.2, 0, -4.4), Vector3(-3.4, 0, -5.75)])
	for at: Vector3 in inside:
		if not await hands.walk(room.to_global(at)):
			hands.trouble.append("cannot walk to %s in the room, at %s" % [at, room.to_local(_player.global_position).snappedf(0.1)])
	_note("inside")
	# The slats are by the window and the prisms under the sheet: each has their own. The cord is held in between
	var moves := 0
	var from := clock
	while not p.is_solved and clock - from < 260.0 and hands.trouble.size() < 4 and not dead:
		var move := p.next_move()
		if move and String(move[0].name).begins_with("Slat") != _my_turn():
			_bot._key("use", false)
			moves += 1
			if not await hands.make(move, moves % 2 == 0):
				hands.trouble.append("move %d, %s to %d, ended at %d" % [moves, move[0].name, move[1], move[0].value])
			await _tick()
		elif _my_turn():
			await _tick()
		else:
			await _grip(p.shutter._cord, func() -> bool:
				var next := p.next_move()
				return p.is_solved or next and String(next[0].name).begins_with("Slat"), 20.0)
	_bot._key("use", false)
	_say("the lens %s by hand, %d moves by this one" % ["solved" if p.is_solved else "NOT SOLVED", moves])
	await _secs(3.0)
	_good(p.is_solved, "the lens is solved")
	if not _my_turn():
		await _ticks_until(func() -> bool: return _noted("outside"), 40.0)
	for at: Vector3 in [Vector3(1.7, 0, -3.0) if _my_turn() else Vector3(-2.2, 0, -2.6), Vector3(0, 0, -1.2), Vector3(0, 0, 0.9)]:
		if not await hands.walk(room.to_global(at)):
			hands.trouble.append("cannot walk out by %s, at %s" % [at, room.to_local(_player.global_position).snappedf(0.1)])
	_note("outside")
	hands.still()
	_good(hands.trouble.is_empty(), "nothing in the way in there: %s" % [hands.trouble])
	hands.queue_free()
	_hands(true)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"topside_turned")), 90.0), "the light changes")
	_good(await _ticks_until(func() -> bool: return _level.light.turned > 0.99, 30.0), "all the way: %.2f" % _level.light.turned)

func _lift_it(_s: Array) -> void:
	var piece := _find("PairMast") as PairMast
	var mine := piece._ends[0 if _my_turn() else 1]
	var side := (mine.global_position - (mine.get_parent() as Node3D).global_position).slide(Vector3.UP).normalized()
	# It lies across the saddle and the grips are on one side of it: whoever has won their fight on the other goes round its end
	var root := (_find("Trapped") as Node3D).global_position
	var near := root + PairMast.FROM.lerp(PairMast.TO, PairMast.HERE)
	if (_player.global_position - near).dot(side) < 0.4:
		var along := (PairMast.TO - PairMast.FROM).slide(Vector3.UP).normalized()
		var ends := [root + PairMast.FROM - along * 2.2, root + PairMast.TO + along * 2.2]
		ends.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(_player.global_position) < b.distance_to(_player.global_position))
		_say("   round the end of the mast by %s" % ends[0].snappedf(0.1))
		await _walk(_land(ends[0] - side * 1.2), "round its end", 0.9)
		await _walk(_land(ends[0] + side * 1.6), "round its end, over", 0.9)
	await _walk(_land(mine.global_position + side * 0.9), "my end of it", 0.7)
	_hands(false)
	_good(await _grip(mine, func() -> bool: return piece.up, 90.0), "both together lift it: %s" % _button(mine))
	_bot._key("use", false)
	_good(await _until(func() -> bool: return bool(Game.flag(&"topside_biscuit")) and not Story.in_cutscene, 60.0), "it is free")
	_hands(true)

func _go_down(s: Array) -> void:
	var hole := _find("Blowhole") as TopsideBlowhole
	await _walk(s[2], s[0], 1.6)
	await _meet("at the rope")
	_hands(false)
	if _my_turn():
		_good(await _ticks_until(func() -> bool:
			_look(hole._rope.use_point())
			_bot._key("use", _player.interact.target == hole._rope and hole._why_not() == "" and Engine.get_physics_frames() % 40 < 8)
			return hole._leaving, 90.0), "one takes the rope, from %s: '%s'" % [_here(), hole._why_not()])
		_bot._key("use", false)
	else:
		_good(await _ticks_until(func() -> bool: return hole._leaving, 100.0), "and the other goes too")
	_good(await _until(func() -> bool: return _finished(), 40.0), "the chapter is over")
