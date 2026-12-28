extends "res://levels/l1_station/test/walk_stage.gd"
# Plays Topside with keys and mouse only, using level 1's walker. One more kind of step:
#   lamp     go in at the lamp room's door, solve it by hand, come out and watch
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
	["the mast", "take", Vector3(-28.3, 43.9, 11.4), "Lift"],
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

var climbs := 0
var _climbing := false
var _steps: Array[Vector3] = []

## Turns corners tighter than level 1's walker: the lighthouse stair is narrow.
class Climber extends Walker:
	## Seconds for which it turns its back on every fight.
	var leaving := 0.0

	func _choose(delta: float) -> void:
		super(delta)
		leaving -= delta
		if leaving > 0.0:
			_target = null

	func _way() -> Vector3:
		_path_wait -= get_physics_process_delta_time()
		if _path_wait <= 0.0:
			_path_wait = 0.4
			_path = path(player, goal)
			# It begins on the ground nearest to the player: not a place to go back to
			if _path.size() > 1 and (_path[0] - player.global_position).slide(Vector3.UP).length() < 0.8:
				_path.remove_at(0)
		while _path.size() > 1 and (_path[0] - player.global_position).slide(Vector3.UP).length() < (0.45 if _since > 4.0 else 0.15):
			_path.remove_at(0)
		# Puzzle rooms have no paths in them, so that no enemy walks in: the last few steps are straight
		var left := goal - player.global_position
		var ends_short := _path.is_empty() or _path[-1].distance_to(goal) > 0.6
		if (_path.size() <= 1 or ends_short) and absf(left.y) < 1.0 and left.length() < 4.0:
			return left * Vector3(1, 0, 1)
		var on := (_path[0] - player.global_position) * Vector3(1, 0, 1) if _path else Vector3.ZERO
		# No key is pressed for less than 0.3 m: it would stand just short of a corner, hop, and stand there again
		if _path.size() > 1 and on.length() < 0.5:
			on = on.normalized() * 0.5
		return on.normalized().cross(Vector3.UP) * _side * 2.0 if _aside > 0.0 else on

## Puzzle rooms have no paths, so the hands walk straight.
class RoomHands extends "res://puzzles/test/hands.gd":
	func walk(goal: Vector3, close := 0.35, limit := 14.0) -> bool:
		var time := 0.0
		while time < limit:
			var here := player.global_position
			if Vector2(here.x - goal.x, here.z - goal.z).length() < close:
				still()
				return true
			var to := Vector3(goal.x, here.y + 1.5, goal.z)
			turn(to)
			key(KEY_W, absf(off(to).x) < 0.4)
			await tick()
			time += get_process_delta_time()
		still()
		return false

	## The ring: in front of the stone, and round the side of the middle nearest the door.
	func stand_for(piece: PuzzlePiece) -> Vector3:
		if puzzle.has_method(&"stand_for"):
			return super(piece)
		if piece is KeyPiece:
			return piece.global_position + piece.global_basis.z * 1.5
		return puzzle.to_global(RingPuzzle.CENTRE + Vector3(0, 0, 1.9))

	func reach(piece: PuzzlePiece) -> bool:
		if puzzle is RingPuzzle and player.interact.target != piece:
			await _round(puzzle.to_local(stand_for(piece)) - RingPuzzle.CENTRE)
		return await super(piece)

	func _round(to: Vector3) -> void:
		for i in 12:
			var at := puzzle.to_local(player.global_position) - RingPuzzle.CENTRE
			# Angles from the door's side, so that nobody goes behind the middle, where the flat stone lies
			var a := atan2(at.x, at.z)
			var b := atan2(to.x, to.z)
			if absf(b - a) < 0.5:
				return
			a = move_toward(a, b, 0.5)
			await walk(puzzle.to_global(RingPuzzle.CENTRE + Vector3(sin(a), 0, cos(a)) * 3.6), 0.5)

## The height of a step is a guess in the table: stand on what is there. Indoors and on decks the table is right.
func _walk(goal: Vector3, title: String, within := REACH) -> void:
	# The fallen mast is not in the paths: stand on this side of it. It lies aslant, from (-38, 15) to (-22.4, 7)
	if title == "the mast" and _player.global_position.z < 15.0 - 0.513 * (_player.global_position.x + 38.0) + 0.4:
		goal = Vector3(-28.9, 43.5, 9.0)
	_mark = goal
	_near = INF
	_idle = 0.0
	await _walk_on(goal, title, within)
	_mark = Vector3.INF

## A fight that goes nowhere: nobody hurt and no nearer the mark for a while. Then it walks away, as anybody would.
var _mark := Vector3.INF
var _near := INF
var _idle := 0.0
var _hurt := 0.0
var _unseen := 0.0

func _mind_the_time() -> void:
	if _mark == Vector3.INF or Story.in_cutscene:
		return
	var hurt := 0.0
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		hurt += maxf(e.health, 0.0)
	var gap := _left(_mark)
	_unseen = 0.0 if is_instance_valid(_bot._target) else _unseen + 1.0 / 60.0
	_idle += 1.0 / 60.0
	if gap < _near - 0.5 or hurt < _hurt - 1.0:
		_near = minf(gap, _near)
		_idle = 0.0
	_hurt = hurt
	if _idle > 20.0 and Game.in_combat() and _bot.leaving < -5.0:
		_say("   leaves the fight at %s" % _here())
		_bot.leaving = 25.0
		_near = INF

## Nor does anybody who has arrived turn back for stragglers out of sight.
func _busy() -> bool:
	if _bot is Climber and (_bot.leaving > 0.0 or _unseen > 3.0 and _mark != Vector3.INF and _flat(_player.global_position - _mark) < 2.0):
		return Story.in_cutscene
	return super()

## Down the cliffs, where no way on foot begins: off the ledge and into the sea, which brings everybody back.
func _climb_out(goal: Vector3, title: String) -> bool:
	if await super(goal, title):
		return true
	if not _cut_off(goal):
		return false
	_say("   no way up from %s: into the sea" % _here())
	_hands(false)
	var time := 0.0
	while time < 20.0 and not dead and _cut_off(goal):
		# Away from the middle of the island, with a hop now and then for what lies in the way; held up there, more to one side
		var out := ((_player.global_position - Vector3(-5, 0, 18)) * Vector3(1, 0, 1)).normalized()
		_look(_player.view.aim_origin() + out.rotated(Vector3.UP, [0.0, 0.8, -0.8][int(time / 4.0) % 3]) * 5.0)
		_bot._key("forward", true)
		_bot._key("jump", fmod(time, 1.5) > 1.2)
		await _tick()
		time += 1.0 / 60.0
	_hands(true)
	_say("   and back at %s after %.0f s" % [_here(), time])
	return not _cut_off(goal)

func _cut_off(goal: Vector3) -> bool:
	var way := Walker.path(_player, goal)
	return _player.global_position.y < 20.0 and way and way[0].distance_to(_player.global_position) > 3.0

## The heights in the table are guesses.
func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()

func _nearest_foe(otherwise: Vector3) -> Vector3:
	return otherwise if _bot.leaving > 0.0 else super(otherwise)

func _walk_on(goal: Vector3, title: String, within: float) -> void:
	if goal.y < 28.5 or goal.y > 45.0:
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(goal + Vector3.UP * 6.0, goal + Vector3.DOWN * 9.0, 1))
		if hit:
			goal.y = hit.position.y
	await super._walk(goal, title, within)

func _tick() -> void:
	await super()
	_mind_the_time()
	var climbing := _player.motor.mode == PlayerMotor.Mode.MANTLE
	if climbing and not _climbing:
		climbs += 1
		_say("climbs a ledge from %s to %s" % [_here(), _player.motor._mantle_to.snapped(Vector3.ONE * 0.1)])
	_climbing = climbing
	if fmod(clock, 0.5) < 1.0 / 60.0:
		if trace and Game.in_combat():
			_say("   %s, target %s, goal %s" % [_state(), _bot._target.id if is_instance_valid(_bot._target) else &"none", _bot.goal])
		_steps.append(_here())
		if _steps.size() > 16:
			_steps.pop_front()

## With honest=1 nobody is moved along and nothing is worked for the walker: a step that fails is left at that.
var honest := false

func _help(goal: Vector3, title: String) -> void:
	_say("   lately at %s" % [_steps])
	var way := Walker.path(_player, goal)
	var hit := _player.get_last_slide_collision()
	_say("   way on %s, floor %s, blocked by %s at %s" % [Array(way.slice(0, 4)).map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1)), _player.is_on_floor(), hit.get_collider().get_path() if hit else "nothing", hit.get_position().snapped(Vector3.ONE * 0.1) if hit else ""])
	if honest:
		stuck += 1
		_say("BLOCKED at %s on the way to '%s' %s, %.1f m left" % [_here(), title, goal, _left(goal)])
		return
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
	honest = opt.has("honest")
	Game.level_id = &"topside"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/topside/topside.tscn")
	for i in 20:
		await get_tree().physics_frame
	Game.checkpoint_reached.connect(func() -> void:
		saved = clock
		_step_at[Game.checkpoint_id] = _doing
		_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void: _say("flag %s" % id))
	_into_the_level(opt)
	_player.health = float(opt.get("hp", "100"))
	Game.loadout.injectors = int(opt.get("injectors", str(Game.loadout.injectors)))
	if opt.has("at"):
		fell_short = false
		var p: PackedFloat64Array = (opt.at as String).split_floats(",")
		await _replay(Vector3(p[0], p[1], p[2]))
		return
	if opt.has("tour"):
		await _tour(opt.get("only", ""))
		fell_short = stuck > 0
		return
	var steps: Array = ROUTE.duplicate()
	if opt.has("side"):
		steps = ROUTE.slice(0, 2) + SIDE + ROUTE.slice(2)
	for k in mini(int(opt.from), steps.size()):
		_grant(steps[k], k == int(opt.from) - 1)
	var i := int(opt.from)
	_step_at[""] = i
	while i < steps.size() and i <= int(opt.to):
		_doing = i
		var began := clock
		if steps[i][1] == "breath":
			await _breath(steps[i])
		elif steps[i][1] == "lamp":
			await _lamp(steps[i])
		else:
			await _step(steps[i])
		await _gather()
		if dead:
			i = await _back_to_the_save(steps, i, opt)
			if i < 0:
				return
			# The paths are laid anew after a retry: without them it would set off blind, and in under the lighthouse stair
			_hands(false)
			for k in 3600:
				if Walker.path(_player, Vector3(64, 14, 4)):
					break
				await _tick()
			_hands(true)
			continue
		_say("%-15s %4.0f s, %s, Biscuit %.0f m" % [steps[i][0], clock - began, _state(), _level.biscuit.global_position.distance_to(_player.global_position)])
		i += 1
	for k in 900:
		if _level.finished:
			break
		await _tick()
	fell_short = stuck > 0 or int(opt.to) >= steps.size() - 1 and not _level.finished
	print("WALK %s in %.0f s, hurt %d, stuck %d, climbs %d, secrets %d, deaths %d %s" % ["COMPLETE" if _level.finished and not stuck else ("finished with help" if _level.finished else "NOT FINISHED"), clock, hurt, stuck, climbs, _secrets(), deaths, _deaths_at])

func _new_bot() -> Bot:
	return Climber.new()

## at=x,y,z: put down where a walk stuck, hold forward in twelve directions, without and with jumps, and say how far each gets.
func _replay(at: Vector3) -> void:
	for zone: Node in _level.find_children("*", "EncounterZone", true, false):
		zone.queue_free()
	while clock < 3.0 or Story.in_cutscene or not _player.controlled:
		await _tick()
	_hands(false)
	# The ways load in real seconds, and without them no wave knows who is cut off
	var home: Vector3 = _level.find_child("PlayerStart").global_position
	while NavigationServer3D.map_get_closest_point(_level.get_world_3d().navigation_map, home).distance_to(home) > 3.0:
		OS.delay_msec(30)
		await get_tree().physics_frame
	for d in 12:
		for jump: bool in [false, true]:
			_player.global_position = at
			_player.velocity = Vector3.ZERO
			_player.reset_physics_interpolation()
			for i in 20:
				await get_tree().physics_frame
			var from := _player.global_position
			_player.view.set_facing(d * TAU / 12.0, 0.0)
			_bot._key("forward", true)
			for i in 150:
				_bot._key("jump", jump and i % 45 < 20)
				await get_tree().physics_frame
			_bot.release_all()
			print("WALK replay %d degrees%s from %s: %.1f m on, now %s" % [d * 30, " jumping" if jump else "", from.snapped(Vector3.ONE * 0.1), (_player.global_position - from).length(), _here()])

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

## Into the lamp room and out again on foot, and every slat and prism moved by hand.
func _lamp(s: Array) -> void:
	var room: PuzzleRoom = _level.find_child("Puzzle_lens")
	await _walk(s[2], "the lamp room's door", 0.4)
	# In and out past the end of what stands in the middle: straight at the prisms it runs into it, and Slat_5 is out of reach from there
	await _by_hand(room, [Vector3(-2.2, 0, -2.6), Vector3(-2.6, 0, -5.4)], [Vector3(-2.6, 0, -5.4), Vector3(-2.2, 0, -2.6)])
	if dead:
		return
	await _watch(360)
	_say("'%s'" % Game.objective)
	await _watch(1500)
	await _leave(room)
	_say("the island has turned %.2f; '%s'" % [_level.light.turned, Game.objective])

## Stands and looks, as a person does, while a fight that was left goes on far below: else it sidesteps back into the room, where no
## path leads out again. Only somebody who comes up to it is fought.
func _watch(ticks: int) -> void:
	for i in ticks:
		var near := get_tree().get_nodes_in_group(&"enemy").any(func(e: Enemy) -> bool: return e.alive and e.hostile_to_player() and e.global_position.distance_to(_player.global_position) < 12.0)
		if near != _bot.is_physics_processing():
			_hands(near)
		await _tick()
	_hands(true)

## A fight may have driven it back into the lamp room: out by the door, round the things on the floor, first on the side where it stands.
func _leave(room: PuzzleRoom) -> void:
	# By where it stands: the room itself only notices a moment later that somebody has gone
	var inside := func() -> bool: return AABB(Vector3(-4.4, -1, -7.7), Vector3(8.8, 4, 8.0)).has_point(room.to_local(_player.global_position))
	if not inside.call():
		return
	var hands := RoomHands.new()
	add_child(hands)
	hands.setup(_player, room.get_child(0), false)
	_hands(false)
	var sides := [Vector3(1.7, 0, -3.0), Vector3(-2.2, 0, -2.6)]
	if room.to_local(_player.global_position).x < 0.0:
		sides.reverse()
	for i in 4:
		await hands.walk(room.to_global(sides[i % 2]), 0.35, 4.0)
		if await hands.walk(room.to_global(Vector3(0, 0, -1.2)), 0.35, 4.0) and await hands.walk(room.to_global(Vector3(0, 0, 0.9)), 0.35, 4.0):
			break
	if inside.call() and not dead:
		stuck += 1
		_say("   trouble: cannot leave the lamp room, at %s" % _here())
	hands.queue_free()
	_hands(true)

## Solves the puzzle in a room with mouse and keys. In and out are places to pass on the way, in the room's own terms.
func _by_hand(room: PuzzleRoom, ways_in: Array, ways_out: Array) -> void:
	var puzzle: QuietPuzzle = room.get_child(0)
	var hands := RoomHands.new()
	add_child(hands)
	hands.setup(_player, puzzle, false)
	_hands(false)
	for at: Vector3 in [Vector3(0, 0, -1.2)] + ways_in:
		if not await hands.walk(room.to_global(at)):
			hands.trouble.append("cannot walk to %s in the room, at %s" % [at, _here()])
	if not puzzle.occupied():
		hands.trouble.append("the room does not know anybody is in it")
	var moves := 0
	var idle := 0
	while not puzzle.is_solved and moves < 80 and idle < 1200 and hands.trouble.size() < 4 and not dead:
		var move := puzzle.next_move()
		if not move:
			idle += 1
			await _tick()
			continue
		moves += 1
		if not await hands.make(move, moves % 2 == 0):
			hands.trouble.append("move %d, %s to %d, ended at %d" % [moves, move[0].name, move[1], move[0].value])
	_say("%s %s by hand in %d moves" % [room.id, "solved" if puzzle.is_solved else "NOT SOLVED", moves])
	for i in 200:
		await _tick()
	for at: Vector3 in ways_out + [Vector3(0, 0, -1.2), Vector3(0, 0, 0.9)]:
		if not await hands.walk(room.to_global(at)):
			hands.trouble.append("cannot walk out by %s, at %s" % [at, _here()])
	# Killed at the puzzle by somebody who came after it: a death, which the walk tells by itself, and no trouble with the room
	if dead:
		hands.trouble.clear()
	for t: String in hands.trouble:
		_say("   trouble: %s" % t)
	stuck += hands.trouble.size()
	hands.queue_free()
	_hands(true)

## With the fights taken away: on foot to every pickup, secret and thing to press or read, nearest first, and the ring by hand.
func _tour(only: String) -> void:
	honest = true
	for zone: Node in _level.find_children("*", "EncounterZone", true, false):
		zone.queue_free()
	for e: Node in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	# The opening scene has to let go first, and the paths take some seconds to be there
	while clock < 3.0 or Story.in_cutscene or not _player.controlled or Walker.path(_player, Vector3(64, 14, 4)).is_empty():
		await _tick()
	var left: Array[Node3D] = []
	for n: Node in _level.find_children("*", "Pickup", true, false) + _level.find_children("*", "Secret", true, false) + get_tree().get_nodes_in_group(&"interactable"):
		if n is Node3D and n not in left and not n is PuzzlePiece and not n is Door and (only.is_empty() or str(n.name) in only.split(",")):
			left.append(n)
	var all := left.size()
	var missed: Array[String] = []
	while left and not dead:
		left = left.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.is_inside_tree())
		if left.is_empty():
			break
		left.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(_player.global_position) < b.global_position.distance_to(_player.global_position))
		var n: Node3D = left.pop_front()
		var title := str(n.name)
		var at := n.global_position
		if not await _visit(n):
			missed.append(title)
			_say("MISSED %s (%s) at %s, from %s, prompt '%s'" % [title, n.get_class() if not n.get_script() else (n.get_script() as Script).get_global_name(), at.snapped(Vector3.ONE * 0.1), _here(), _player.interact._text])
		elif trace:
			_say("%s at %s" % [title, _here()])
	if only.is_empty() or "ring" in only.split(","):
		var room: PuzzleRoom = _level.find_child("Puzzle_ring")
		for at: Vector3 in [Vector3(64, 14, 4), Vector3(64, 26, -74), Vector3(22, 30, -121)] if only else []:
			await _walk(at, "the way to the ring")
		await _walk(room.to_global(Vector3(0, 0, 1.6)), "the ring", 0.5)
		await _by_hand(room, [Vector3(0, 0, -3.0)], [Vector3(0, 0, -3.0)])
	print("TOUR %d of %d things reached in %.0f s, trouble %d, missed %s" % [all - missed.size(), all, clock, stuck, missed])

func _visit(n: Node3D) -> bool:
	var at := n.global_position
	# With full pockets nothing can be taken
	Game.loadout.reserve.clear()
	Game.loadout.injectors = 0
	Game.loadout.flares = 0
	if n is Secret and n.found:
		return true
	var hit := n.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 4.0, Layers.WORLD))
	var floor_ := NavigationServer3D.map_get_closest_point(n.get_world_3d().navigation_map, hit.position if hit else at)
	_hands(true)
	_bot.goal = floor_
	var time := 0.0
	var still := 0.0
	var best := INF
	var close := 0.45 if n is Pickup or n is Secret else 1.0
	while not dead and still < 8.0 and time < 120.0:
		await _tick()
		if Story.in_cutscene:
			continue
		time += 1.0 / 60.0
		still += 1.0 / 60.0
		if not is_instance_valid(n) or not n.is_inside_tree() or (n is Secret and n.found):
			return true
		if (_player.global_position - floor_).length() < close + 0.3:
			break
		var gap := _left(floor_)
		if gap < best - 0.3:
			best = gap
			still = 0.0
		if trace and fmod(time, 2.0) < 1.0 / 60.0:
			_say("   %s at %s, to %s, %.1f m left, best %.1f, path of %d" % [n.name, _here(), floor_, gap, best, Walker.path(_player, floor_).size()])
	_bot.goal = Vector3.INF
	_hands(false)
	var ok := false
	for i in 150:
		if not is_instance_valid(n) or not n.is_inside_tree() or (n is Secret and n.found) or _player.interact.target == n:
			ok = true
			break
		_look(n.call("use_point") if n.has_method(&"use_point") else at)
		await _tick()
	# Something small beside it may be taken first; a pickup must really be had
	if ok and is_instance_valid(n) and n is Pickup and n.is_inside_tree():
		_bot._key("use", true)
		for i in 20:
			await _tick()
		_bot._key("use", false)
		ok = not is_instance_valid(n) or not n.is_inside_tree()
	_hands(true)
	return ok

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
