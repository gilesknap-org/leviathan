extends "res://levels/l1_station/test/walk_stage.gd"
# Plays Topside with keys and mouse only, using level 1's walker. One more kind of step:
#   lamp     go in at the lamp room's door, let the puzzle solve itself, come out and watch
#   breath   walk there, wait until Play/<extra>'s offer reads <fifth>, then use it; <sixth> times

const ROUTE := [
	["the smoke", "go", Vector3(100, 3, -10), ""],
	["rope", "take", Vector3.INF, "Rope"],
	["the road", "go", Vector3(64, 14, 4), ""],
	["lamp foot", "go", Vector3(61, 21, -86), ""],
	["gallery", "go", Vector3(62.2, 41.6, -91.0), ""],
	["the lens", "lamp", Vector3(60, 41.6, -90.3), "Crank"],
	["rig edge", "go", Vector3(-44, 28, 82), ""],
	["the drill won", "clear", Vector3(-55, 28, 70), "RigFight"],
	["the drill", "take", Vector3(-53, 29, 67.6), "DrillStop"],
	["the saddle won", "clear", Vector3(-31, 42, 11), "BiscuitFight"],
	["the mast", "take", Vector3(-28.9, 43.5, 9.0), "Lift"],
	["the lip", "go", Vector3(-13.5, 50, 18.5), ""],
	["down", "breath", Vector3(-0.9, 45, 17.4), "Blowhole/Rope", "Climb down the rope", 1],
]
const SIDE := [
	["the jetty", "go", Vector3(88.5, 3, 14.5), ""],
	["the Nellie", "breath", Vector3(103.3, 3.1, 16.8), "Nellie/Winch", "Haul on the winch line", 3],
	["kite hill", "go", Vector3(40, 27, 102), ""],
	["the kite", "take", Vector3.INF, "String"],
	["the ring", "go", Vector3(3, 27, -115), ""],
	["the west", "go", Vector3(-68, 25, -8), ""],
]

var _steps: Array[Vector3] = []

## Turns corners tighter than level 1's walker: the lighthouse stair is narrow.
class Climber extends Walker:
	func _way() -> Vector3:
		_path_wait -= get_physics_process_delta_time()
		if _path_wait <= 0.0:
			_path_wait = 0.4
			_path = path(player, goal)
		while _path.size() > 1 and (_path[0] - player.global_position).slide(Vector3.UP).length() < 0.45:
			_path.remove_at(0)
		# Puzzle rooms have no paths in them, so that no enemy walks in: the last few steps are straight
		var left := goal - player.global_position
		var ends_short := _path.is_empty() or _path[-1].distance_to(goal) > 0.6
		if (_path.size() <= 1 or ends_short) and absf(left.y) < 1.0 and left.length() < 4.0:
			return left * Vector3(1, 0, 1)
		return (_path[0] - player.global_position) * Vector3(1, 0, 1) if _path else Vector3.ZERO

## The height of a step is a guess in the table: stand on what is there. Indoors and on decks the table is right.
func _walk(goal: Vector3, title: String, within := REACH) -> void:
	if goal.y < 28.5 or goal.y > 45.0:
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(goal + Vector3.UP * 6.0, goal + Vector3.DOWN * 9.0, 1))
		if hit:
			goal.y = hit.position.y
	await super(goal, title, within)

func _tick() -> void:
	await super()
	if fmod(clock, 0.5) < 1.0 / 60.0:
		_steps.append(_here())
		if _steps.size() > 16:
			_steps.pop_front()

func _help(goal: Vector3, title: String) -> void:
	_say("   lately at %s" % [_steps])
	var way := Walker.path(_player, goal)
	var hit := _player.get_last_slide_collision()
	_say("   way on %s, floor %s, blocked by %s at %s" % [Array(way.slice(0, 4)).map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1)), _player.is_on_floor(), hit.get_collider().get_path() if hit else "nothing", hit.get_position().snapped(Vector3.ONE * 0.1) if hit else ""])
	super(goal, title)

func _clear(post: Vector3, zone: EncounterZone, title: String) -> void:
	await super(post, zone, title)
	if not zone.done:
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive:
				_say("   left alive: %s at %s, dormant %s, hunting %s, on floor %s" % [e.id, e.global_position.snapped(Vector3.ONE * 0.1), e.dormant, e.is_hunting(), e.is_on_floor()])
		dead = true

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://walk_topside_%d.json" % OS.get_process_id()
	SaveFile.erase()
	seed(int(opt.seed))
	trace = opt.has("trace")
	Game.level_id = &"topside"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/topside/topside.tscn")
	for i in 20:
		await get_tree().physics_frame
	_level = Game.level
	_player = _level.player
	_player.invulnerable = opt.has("calm")
	_player.health = float(opt.get("hp", "100"))
	Game.loadout.injectors = int(opt.get("injectors", str(Game.loadout.injectors)))
	_player.health_changed.connect(_note_health)
	_player.died.connect(func(hit: Hit) -> void:
		dead = true
		_say("DIED at %s to %s" % [_here(), hit.source.name if is_instance_valid(hit.source) else str(hit.kind)]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void: _say("flag %s" % id))
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: _say("fight %s, %s" % [zone.name, _state()]))
		zone.completed.connect(func() -> void: _say("won %s, %s" % [zone.name, _state()]))
	_bot = Climber.new()
	_bot.setup(_player, StringName(opt.skill), int(opt.seed))
	add_child(_bot)
	var steps: Array = ROUTE.duplicate()
	if opt.has("side"):
		steps = ROUTE.slice(0, 2) + SIDE + ROUTE.slice(2)
	for i in steps.size():
		if i < int(opt.from):
			_grant(steps[i], i == int(opt.from) - 1)
			continue
		if i > int(opt.to):
			break
		var began := clock
		if steps[i][1] == "breath":
			await _breath(steps[i])
		elif steps[i][1] == "lamp":
			await _lamp(steps[i])
		else:
			await _step(steps[i])
		await _gather()
		if dead:
			print("WALK FAILED: died on the way to '%s'" % steps[i][0])
			return
		_say("%-15s %4.0f s, %s, Biscuit %.0f m" % [steps[i][0], clock - began, _state(), _level.biscuit.global_position.distance_to(_player.global_position)])
	for i in 900:
		if _level.finished:
			break
		await _tick()
	print("WALK %s in %.0f s, hurt %d, stuck %d, secrets %d" % ["COMPLETE" if _level.finished and not stuck else ("finished with help" if _level.finished else "NOT FINISHED"), clock, hurt, stuck, _secrets()])

func _secrets() -> int:
	return _level.find_children("*", "Secret", true, false).filter(func(s: Node) -> bool: return s.get("found") == true).size()

## Starting late: what the earlier steps would have done.
func _grant(s: Array, last: bool) -> void:
	var flags := {"Rope": "topside_rope", "Crank": "puzzle_lens", "RigFight": "topside_rig", "DrillStop": "topside_drill", "BiscuitFight": "topside_saddle"}
	if flags.has(s[3]):
		Game.set_flag(StringName(flags[s[3]]))
	if str(s[3]).ends_with("Fight"):
		_level.find_child(s[3]).free()
	if last and s[2] != Vector3.INF:
		_player.global_position = s[2] + Vector3.UP * 0.3
		_level.find_child("YardFight").queue_free()
		if s[3] == "DrillStop":
			Story.stop()
			_player.global_position = Vector3(-42, _level._floor(-42, 32) + 0.1, 32)

func _lamp(s: Array) -> void:
	var room := _level.find_child("Puzzle_lens")
	var puzzle: Node = room.get_child(0) if room.get_child_count() else null
	if not puzzle or not puzzle.has_method(&"solve"):
		await _step([s[0], "take", s[2] + Vector3(0, 0, -2.3), s[3]])
		return
	await _walk(s[2], "the lamp room's door", 0.4)
	await _walk(s[2] + Vector3(0, 0, -3.6), "the lamp room", 0.4)
	if not puzzle.call(&"occupied"):
		stuck += 1
		_say("not in the lamp room, from %s" % _here())
	puzzle.call(&"solve")
	while not Game.flag(&"puzzle_lens"):
		await _tick()
	for i in 360:
		await _tick()
	_say("'%s'" % Game.objective)
	await _walk(s[2], "out of the lamp room", 0.4)
	for i in 1500:
		await _tick()
	_say("the island has turned %.2f; '%s'" % [_level.light.turned, Game.objective])

func _breath(s: Array) -> void:
	await _walk(s[2], s[0], 0.9)
	var node: Interactable = _level.find_child(str(s[3]).get_slice("/", 0), true, false).get_node(str(s[3]).get_slice("/", 1))
	var uses := [0]
	node.used.connect(func(_p: Player) -> void: uses[0] += 1)
	var time := 0.0
	_hands(false)
	while uses[0] < s[5] and time < 150.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		_look(node.global_position)
		_bot._key("use", node.enabled and node.ready_to_use() and node.verb == s[4] and is_instance_valid(_player.interact.target))
	_bot._key("use", false)
	if uses[0] < s[5]:
		stuck += 1
		_say("%s: used %d of %d times, offer '%s' ready %s, prompt '%s', from %s" % [s[3], uses[0], s[5], node.verb, node.ready_to_use(), _player.interact._text, _here()])
	if s[0] != "down":
		_hands(true)
