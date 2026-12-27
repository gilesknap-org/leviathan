extends "res://levels/l3_cisterns/test/run_stage.gd"
# The playthrough without any help. Where run_stage.gd would move the player, press a thing for them, set a flag or let a puzzle
# solve itself, this presses keys instead, and if that does not do it, it says BLOCK and ends where it stands.
# way=perches: by the rings to the rib stair's upper window, past the terrace. way=sides: the low door and the lance shelf, in and out again.
# way=touch: put down near each, it walks in and does by hand what no way passes: the choir door's rivets, the locks, the humming pipe, the two reels.
# The tide is waited for, not set. Steps of its own: stair (the drowned stair), threads (the grapple).

const START := 4
const REST := 8
const STAIR := [
	["nav", Vector3(-24, 3.0, 5)], ["nav", Vector3(-31, 3.8, 6)],
	["swim", Vector3(-37.9, 3.6, 4.4)], ["swim", Vector3(-40.4, 5.8, 2.0)], ["swim", Vector3(-44, 7.8, -0.5)], ["nav", Vector3(-46, 9.8, -7)],
	["swim", Vector3(-46, 9.4, -13)], ["swim", Vector3(-46.3, 10.8, -22)], ["nav", Vector3(-15, 17.8, -29)],
]
const FOOT := Vector3(-7, 1.0, -8)
const PERCHES := [["HookFirst", Vector3(-8.5, 5.2, -13)], ["HookSecond", Vector3(10, 10.4, -9.5)], ["HookPerch", Vector3(-12.2, 12.9, -0.5)],
	["HookWindow", Vector3(-15, 21.5, -4.4)], ["HookLedge", Vector3(-14.4, 27, 7.5)]]
const THREADS := [["HookFirst", Vector3(-8.5, 5.2, -13)], ["HookSecond", Vector3(10, 10.4, -9.5)], ["HookLip", Vector3(3, 15.8, -21)]]

var _swim: CisternSwim
var _spent := 0.0
var _been_up := false
var _up_now := false
var _climbing := false

func play(args: PackedStringArray) -> void:
	var way := "choir"
	for a in args:
		if a.begins_with("way="):
			way = a.trim_prefix("way=")
	if way in ["touch", "lock", "dry"]:
		route = [["the hands' work", way, Vector3.INF, ""]]
	elif way != "choir":
		var own: Array = [[way, way, Vector3.INF, ""]]
		route = ROUTE.slice(0, START) + own + ([] if way == "sides" else ROUTE.slice(11 if way == "perches" else REST))
	else:
		route = ROUTE.slice(0, START + 1) + [["nave rivets", "pick", Vector3(44.6, 3.4, 8.4), "RivetsNave"], ["nave flares", "pick", Vector3(35.8, 3.4, 10.8), "FlaresNave"]] + ROUTE.slice(START + 1)
	await super(args)

func _enter() -> void:
	Game.loadout.give_weapon(&"grapple")
	await super()
	_swim = _level.find_children("*", "CisternSwim", true, false)[0]

func _do(s: Array) -> bool:
	if _opt.has("at"):
		var p: Array = Array(String(_opt.at).split_floats(","))
		var q: Array = Array(String(_opt.goal).split_floats(","))
		await _replay(Vector3(p[0], p[1], p[2]), Vector3(q[0], q[1], q[2]))
		dead = true
		stalled = true
		return false
	return await super(s)

func _step(s: Array) -> void:
	match s[1]:
		"stair": await _stair()
		"threads": await _threads()
		"perches": await _threads(PERCHES)
		"sides": await _sides()
		"touch": await _touches()
		"lock": await _lock()
		"dry": await _spanner()
		"pick":
			var had := [Game.loadout.reserve.get("rivets", 0), Game.loadout.flares]
			var there := is_instance_valid(_find(s[3]))
			await _walk(s[2], s[0], 0.8)
			_say("   %s: there before %s, there after %s, rivets and flares %s then %s" % [s[3], there, is_instance_valid(_find(s[3])), had, [Game.loadout.reserve.get("rivets", 0), Game.loadout.flares]])
		_: await super(s)

func _tick() -> void:
	await super()
	if _player:
		_note_climb()
	if _swim and _swim.under and _swim.breath <= 0.0:
		_spent += 1.0 / 60.0
		if fmod(_spent, 1.0) < 1.0 / 60.0:
			_say("out of breath at %s, %.0f s in all" % [_here(), _spent])

## Every climb, and every ledge the hand would reach but for the ceiling over it.
func _note_climb() -> void:
	var m := _player.motor
	if m.mode == PlayerMotor.Mode.MANTLE:
		if not _up_now:
			_say("climb from %s to %s" % [m._mantle_from.snapped(Vector3.ONE * 0.1), m._mantle_to.snapped(Vector3.ONE * 0.1)])
		_up_now = true
		return
	_up_now = false
	if m.mode != PlayerMotor.Mode.WALK or not _bot._down.has("jump"):
		return
	var dir := (_player.view.forward() * Vector3(1, 0, 1)).normalized()
	if m._find_ledge(dir) != Vector3.INF:
		return
	var space := _player.get_world_3d().direct_space_state
	var feet := _player.global_position
	for y: float in [0.55, 1.1, 1.6]:
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * y, feet + Vector3.UP * y + dir * (PlayerMotor.RADIUS + PlayerMotor.MANTLE_REACH), Layers.WORLD))
		if not wall:
			continue
		if absf((wall.normal as Vector3).y) > 0.35:
			return
		var over: Vector3 = wall.position + dir * 0.28
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, feet.y + PlayerMotor.MANTLE_MAX + 0.1, over.z), Vector3(over.x, feet.y + 0.45, over.z), Layers.WORLD))
		if not top or (top.normal as Vector3).y < 0.7:
			return
		var ledge: Vector3 = top.position + Vector3.UP * 0.02
		if m._fits(ledge, PlayerMotor.CROUCH_HEIGHT) and m._fits(Vector3(feet.x, ledge.y, feet.z), PlayerMotor.CROUCH_HEIGHT):
			_say("REFUSED climb from %s to %s" % [feet.snapped(Vector3.ONE * 0.1), ledge.snapped(Vector3.ONE * 0.1)])
		return

func _block(what: String) -> void:
	if dead:
		return
	stuck += 1
	stalled = true
	dead = true
	_hands(false)
	print("BLOCK way ahead %s, walls %s" % [Array(_bot._path.slice(0, 4)).map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1)), _touching()])
	print("BLOCK %s; %s, on floor %s, afloat %s, tide %.1f, in combat %s" % [what, _state(), _player.is_on_floor(), _swim.afloat, WorldFx.tide, Game.in_combat()])

func _touching() -> Array:
	var out := []
	for i in _player.get_slide_collision_count():
		var c := _player.get_slide_collision(i)
		out.append("%s n %s" % [(c.get_collider() as Node).name, c.get_normal().snapped(Vector3.ONE * 0.1)])
	return out

## at=x,y,z to=x,y,z: put down at a spot where a walk stuck, hold forward (and jump now and then) in twelve directions, and say how far each gets.
func _replay(at: Vector3, to: Vector3) -> void:
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.load_state(true)
	_hands(false)
	for d in 13:
		for jump: bool in [false, true]:
			_player.global_position = at
			_player.velocity = Vector3.ZERO
			_player.reset_physics_interpolation()
			for i in 20:
				await get_tree().physics_frame
			var from := _player.global_position
			var dir := ((to - from) * Vector3(1, 0, 1)).normalized() if d == 0 else Vector3.FORWARD.rotated(Vector3.UP, (d - 1) * TAU / 12.0)
			_player.view.set_facing(atan2(-dir.x, -dir.z), 0.0)
			_bot._key("forward", true)
			for i in 150:
				_bot._key("jump", jump and i % 45 < 20)
				await get_tree().physics_frame
			_bot.release_all()
			var gone := _player.global_position - from
			print("WALK replay %s%s from %s: %.1f m on, now %s" % ["to the goal" if d == 0 else "%d degrees" % ((d - 1) * 30), " jumping" if jump else "", from.snapped(Vector3.ONE * 0.1), gone.dot(dir), _here()])

# ---- where the other walk helps ----------------------------------------

## The walk of the other test, but where that one gives up and moves the player, this steps off by keys to one side and another,
## says where, and calls it a block after six tries. Knocked off the terrace into the bell, it climbs the drowned stair again.
func _walk(goal: Vector3, title: String, within := REACH) -> void:
	_hands(true)
	_bot.goal = goal
	var best := INF
	var still := 0.0
	var alone := 0.0
	var seconds := 0.0
	var sticks := 0
	var empty := 0.0
	while not dead:
		await _tick()
		if Story.in_cutscene:
			continue
		_bot.goal = goal
		# Nobody has died and nothing has been gained: it walks away from this fight
		if _idle > 25.0 and _swimmer.leaving < -10.0:
			_say("   leaves the fight at %s" % _here())
			_swimmer.leaving = 20.0
		seconds += 1.0 / 60.0
		empty = empty + 1.0 / 60.0 if _dry() and Game.in_combat() else 0.0
		if empty > 10.0:
			await _charge()
			empty = 0.0
			continue
		# The Eye has opened: from here the level carries one out by itself
		if Game.flag(&"revealed"):
			break
		if _fallen_from(goal):
			_say("   down in the bell at %s: up the drowned stair again" % _here())
			_climbing = true
			await _stair()
			_climbing = false
			_hands(true)
			best = INF
			still = 0.0
			seconds = 0.0
			continue
		if _in_lock() and (not _busy() or alone > 3.0):
			await _out_of_lock(goal)
			_hands(true)
			best = INF
			still = 0.0
			seconds = 0.0
			continue
		var gap := _player.global_position - goal
		if Vector2(gap.x, gap.z).length() < within and absf(gap.y) < 1.6 and _player.is_on_floor() and (not _busy() or alone > 6.0):
			break
		alone = alone + 1.0 / 60.0 if Game.in_combat() and not is_instance_valid(_bot._target) else 0.0
		if _busy() and alone <= 6.0:
			still = 0.0
			best = INF
			continue
		var door := _door_ahead()
		if door:
			await _open(door)
			continue
		var left := _left(_bot.goal)
		still += 1.0 / 60.0
		if left < best - 0.3:
			best = left
			still = 0.0
		# Held up at a step, one hops
		if still > 2.0 and fmod(still, 1.5) < 1.0 / 60.0:
			_bot.tap("jump", 0.25)
		if still < 12.0 and seconds < 300.0:
			continue
		sticks += 1
		print("STICK %d at %s going to '%s' %s, %.1f m left, way ahead %s, touching %s, tide %.1f" % [sticks, _here(), title, goal, _left(goal), Array(_bot._path.slice(0, 3)).map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1)), _touching(), WorldFx.tide])
		if sticks > 6 or seconds > 300.0:
			_block("going to '%s' %s, %.1f m left" % [title, goal, _left(goal)])
			return
		_hands(false)
		await _steer(_player.global_position + Vector3(cos(sticks * 2.4), 0, sin(sticks * 2.4)) * 2.0, 0.4, 2.0)
		_hands(true)
		still = 0.0
		best = INF
	_bot.goal = Vector3.INF

func _open(door: Door) -> void:
	_hands(false)
	var side := signf(door.to_local(_player.global_position).z)
	if not await _press(door.to_global(Vector3(0, 1.15, side * (door.size.z * 0.5 + 0.12))), func() -> bool: return door.is_open, 0.0):
		_block("door %s will not open" % door.name)
	_hands(true)

func _use(s: Array) -> void:
	var node := _find(s[3])
	if not node:
		_block("nothing called %s" % s[3])
		return
	var spent := [false]
	if node is Interactable:
		(node as Interactable).used.connect(func(_p: Player) -> void: spent[0] = true)
	for i in 3:
		await _walk(s[2], s[0], 1.1)
		if dead:
			return
		_hands(false)
		var point: Vector3 = node.call("use_point") if node.has_method(&"use_point") else node.global_position
		if await _press(point, func() -> bool: return not is_instance_valid(node) or spent[0] or not node.is_inside_tree(), float(node.get("hold_time")) if node.get("hold_time") != null else 0.0):
			_hands(true)
			return
		_say("missed %s from %s, prompt '%s'" % [s[3], _here(), _player.interact._text])
	_block("could not use %s" % s[3])

## The cards: takes each strip off the string and hangs it, by looking and pressing.
func _puzzle(room: PuzzleRoom, title: String) -> void:
	await _walk(room.to_global(Vector3(0, 0, 1.2)), title, 0.6)
	if dead:
		return
	_hands(false)
	var puzzle := room.get_child(0) as QuietPuzzle
	for p: Vector3 in [Vector3(0, 0, -1.2), Vector3(-2.2, 0, -1.7)]:
		await _steer(room.to_global(p), 0.3, 8.0)
	var moves := 0
	while not puzzle.is_solved and not dead:
		var move := puzzle.next_move()
		var strip: CarryPiece = move[0]
		var slot := strip.carry.slots[int(move[1])]
		var from := room.to_local(strip.global_position)
		var to := room.to_local(slot.global_position)
		await _steer(room.to_global(Vector3(-2.5, 0, clampf(from.z, -4.6, -1.5))), 0.3, 8.0)
		if not await _touch(puzzle, strip, func() -> bool: return strip.carry.held == strip):
			_block("could not take %s, prompt '%s'" % [strip.name, _player.interact._text])
			return
		await _steer(room.to_global(Vector3(-2.4, 0, -4.6)), 0.4, 8.0)
		await _steer(room.to_global(Vector3(to.x, 0, -4.6)), 0.3, 8.0)
		if not await _touch(puzzle, slot, func() -> bool: return strip.carry.held == null):
			_block("could not hang %s, prompt '%s'" % [strip.name, _player.interact._text])
			return
		moves += 1
		_idle = 0.0
		_say("   %s hung" % strip.name)
		await _steer(room.to_global(Vector3(-2.4, 0, -4.6)), 0.4, 8.0)
	_say("   the cards by hand, %d strips" % moves)
	for p: Vector3 in [Vector3(-2.2, 0, -1.7), Vector3(0, 0, -1.2), Vector3(0, 0, 1.2)]:
		if not await _steer(room.to_global(p), 0.4, 10.0):
			_block("could not leave the card room")
	_bot.release_all()
	_hands(true)

func _touches() -> void:
	await _put_down(Vector3(17, 2.3, 8))
	await _step(["choir door rivets", "pick", Vector3(26.4, 2.3, 6.9), "RivetsChoirDoor"])
	await _put_down(Vector3(2.4, 18.2, -44))
	await _locks(_find("Puzzle_locks") as PuzzleRoom)
	await _put_down(Vector3(45.5, 5.3, -12))
	await _walk(Vector3(58, 6.3, -18), "the humming pipe")
	_hands(false)
	await _steer(Vector3(58.8, _player.global_position.y, -20.4), 0.4, 8.0)
	await _strike("Answer")
	await _put_down(Vector3(17, 33.7, 26.5))
	await _walk(Vector3(24.8, 33.4, 25.0), "the reels", 0.8)
	for id: String in ["CopyHere", "CopyHello"]:
		await _strike(id)
	_say("   flags: here %s, hello %s" % [Game.flag(&"phrase_here"), Game.flag(&"phrase_hello")])
	if not (Game.flag(&"phrase_here") and Game.flag(&"phrase_hello")):
		_block("a reel was not heard")
	if not dead:
		print("RUN PART the hands' work passed in %.0f s" % clock)
	dead = true
	stalled = true

## way=dry dry=1: nothing left to fire, down in the terrace pool, and a spitter on the terrace. Can the spanner end it?
func _spanner() -> void:
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.load_state(true)
	for at: Vector3 in [Vector3(-3.3, 17.9, -31.9), Vector3(-10.3, 17.9, -25.3), Vector3(9.5, 17.9, -34.5)]:
		_player.health = 100.0
		await _put_down(Vector3(7.7, 16.6, -29.5))
		var e: Enemy = (load("res://enemies/spitter.tscn") as PackedScene).instantiate()
		_level.add_child(e)
		e.global_position = at
		e.told(_player.global_position, 0.1)
		var began := clock
		while is_instance_valid(e) and e.alive and clock - began < 90.0 and not dead:
			_idle = 0.0
			await _tick()
			await _charge()
		_say("   dry against a spitter from %s: %s after %.0f s, hp %d" % [at, "still there" if is_instance_valid(e) and e.alive else "dead", clock - began, _player.health])
	dead = true
	stalled = true

## way=lock: fallen back into the first lock at eight states of the tide, how long until one is out again by holding forward and hopping?
## out=0 back to the shore side, out=1 straight at the ledge above, out=2 by the raft, waiting on it for the high water.
## out=3 and 4: the same from the bed of the second lock, to the near mouth and the far one. out=5: from right under the near lip.
func _lock() -> void:
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.load_state(true)
	_hands(false)
	var out := int(_opt.get("out", "0"))
	var began_all := 0
	for k in 8:
		for from: Vector3 in ([Vector3(-46, 6.8, -10), Vector3(-43, 6.8, -14), Vector3(-48.5, 6.8, -16)] if out in [3, 4] else [Vector3(-45.3, 7.4, -8.1), Vector3(-44.8, 7.4, -8.4), Vector3(-47.4, 7.4, -8.4)] if out == 5 else [Vector3(-39, 0.6, 3), Vector3(-33, 0.6, 6), Vector3(-34, 0.6, 1.6)]):
			WorldFx.current.time = WorldFx.current.tide_period * k / 8.0
			_player.global_position = from
			_player.velocity = Vector3.ZERO
			_idle = 0.0
			await _tick()
			if _opt.has("only") and began_all > 0:
				dead = true
				stalled = true
				return
			began_all += 1
			var began := clock
			var tide := WorldFx.tide
			var there := false
			if out == 0:
				there = await _steer(Vector3(-28.8, 3.65, 5.4), 0.6, 45.0)
			elif out > 2:
				there = await _steer({3: Vector3(-46, 9.8, -6.0), 4: Vector3(-46.3, 10.8, -21.5), 5: Vector3(-45.2, 9.4, -4.5)}[out], 0.8, 45.0)
			else:
				while not there and clock - began < 60.0:
					_idle = 0.0
					if out == 2 and await _steer(STAIR[2][1], 0.8, 12.0):
						await _wait_tide(true)
					there = await _steer(STAIR[3][1], 0.8, 45.0 if out == 1 else 6.0)
			if not there:
				_say("   touching %s, in hand %s, mode %d, down %s, facing %.1f, speed %s, wish %s" % [_touching(), _player.controlled, _player.motor.mode, _bot._down, _player.view.yaw, _player.velocity, _player.motor._wish()])
			_say("   out %d from %s, tide %.1f %s: %s after %.0f s, %s" % [out, from, tide, "rising" if k in [0, 1, 6, 7] else "falling", "out" if there else "STILL IN", clock - began, _here()])
	dead = true
	stalled = true

func _put_down(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_idle = 0.0
	for i in 40:
		await _tick()

## Turn to a thing and press when it is the thing that would answer.
func _strike(id: String) -> void:
	if dead:
		return
	var node := _find(id) as Interactable
	var spent := [false]
	node.used.connect(func(_p: Player) -> void: spent[0] = true)
	_hands(false)
	for i in 360:
		_look(node.use_point())
		_bot._key("use", _player.interact.target == node and i % 40 < 12)
		await _tick()
		if spent[0]:
			break
	_bot._key("use", false)
	if spent[0]:
		_say("   %s used from %s, %.1f m from the eye" % [id, _here(), _player.view.aim_origin().distance_to(node.use_point())])
	else:
		_block("could not use %s, prompt '%s'" % [id, _player.interact._text])
	# Until it has played out
	for i in 400:
		await _tick()
	_hands(true)

## In from the camp, each wheel and gate from the floor before it, and out again.
func _locks(room: PuzzleRoom) -> void:
	await _walk(room.to_global(Vector3(0, 0, 1.2)), "the locks", 0.6)
	if dead:
		return
	_hands(false)
	var puzzle := room.get_child(0) as LocksPuzzle
	var way: Array[Vector3] = [Vector3(0, 0, -1.2), Vector3(0, 0, -7.0), Vector3(0, 0, -8.0)]
	for p in way:
		await _steer(room.to_global(p), 0.3, 8.0)
	var moves := 0
	while not puzzle.is_solved and not dead:
		_idle = 0.0
		var move := puzzle.next_move()
		if not move:
			await _tick()
			continue
		var piece: PuzzlePiece = move[0]
		await _steer(room.to_global(Vector3(piece.position.x, 0, -8.0)), 0.3, 8.0)
		if not await _touch(puzzle, piece, func() -> bool: return puzzle.busy):
			_block("%s does not answer, prompt '%s'" % [piece.name, _player.interact._text])
			return
		moves += 1
		_say("   %s from %s" % [piece.name, room.to_local(_player.global_position).snapped(Vector3.ONE * 0.1)])
	_say("   the locks by hand, %d moves, solved %s" % [moves, puzzle.is_solved])
	way.reverse()
	for p in way + ([Vector3(0, 0, 1.2)] as Array[Vector3]):
		if not await _steer(room.to_global(p), 0.4, 10.0):
			_block("could not leave the locks")
	_hands(true)

## Down in the bell again, off the terrace or anything above it.
func _fallen_from(goal: Vector3) -> bool:
	_been_up = _been_up or _player.global_position.y > 17.0
	return _been_up and not _climbing and _player.global_position.y < 13.0 and goal.y > 16.0 and _player.global_position.x < 24.0

## Look at a piece until it answers, then press.
func _touch(puzzle: QuietPuzzle, piece: PuzzlePiece, done: Callable) -> bool:
	for i in 360:
		if done.call():
			_bot._key("use", false)
			return true
		_look(piece.global_transform * piece.box.get_center())
		_bot._key("use", puzzle.aimed == piece and _player.interact.target == piece and i % 40 < 12)
		await _tick()
	_bot._key("use", false)
	return false

## A fight to its end. Down in the bell one goes back up to it, and with nothing to fire one strikes.
func _clear(post: Vector3, zone: EncounterZone, title: String) -> void:
	await _walk(post, title, 2.5)
	var time := 0.0
	var empty := 0.0
	while is_instance_valid(zone) and not zone.done and time < 240.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		empty = empty + 1.0 / 60.0 if _dry() and zone.running else 0.0
		# Shells do not reach across the pool: then too one goes up to it
		if empty > 8.0 or _idle > 20.0 and zone.running:
			await _charge()
			empty = 4.0
		elif _fallen_from(post) and not is_instance_valid(_bot._target):
			await _walk(post, title, 2.5)
		elif zone.running or Story.in_cutscene:
			_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else _nearest_foe(post)
		elif time > 20.0:
			break
	if not is_instance_valid(zone):
		return
	if not zone.done:
		_block("%s was not won" % zone.name)

# ---- hands and feet ----------------------------------------------------

## The mouse is felt a frame late, so a thing right behind must always be turned to the same way round, or the view hangs between two.
func _look(point: Vector3) -> void:
	var to := point - _player.view.aim_origin()
	if absf(wrapf(atan2(-to.x, -to.z) - _player.view.yaw, -PI, PI)) > 2.4:
		_bot._turn(Vector2(0.4, 0.0))
		return
	super(point)

func _dry() -> bool:
	var kit := Game.loadout
	return kit.loaded.get("rivet_gun", 0) + kit.loaded.get("breacher", 0) + kit.reserve.get("rivets", 0) + kit.reserve.get("shells", 0) == 0

## Nothing left to fire: goes up to whatever hunts and strikes it.
func _charge() -> void:
	var foe: Enemy
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.is_hunting() and (not foe or e.global_position.distance_to(_player.global_position) < foe.global_position.distance_to(_player.global_position)):
			foe = e
	if not foe:
		return
	_say("   nothing to fire, or nothing that reaches: at the %s with the spanner, %.0f m off" % [foe.id, foe.global_position.distance_to(_player.global_position)])
	_hands(false)
	var time := 0.0
	while time < 15.0 and not dead and is_instance_valid(foe) and foe.alive:
		var gap := foe.global_position.distance_to(_player.global_position)
		if gap > 2.2:
			var way := NavigationServer3D.map_get_path(_player.get_world_3d().navigation_map, _player.global_position, foe.global_position, true)
			var next := foe.global_position
			for at in way:
				if (at - _player.global_position).slide(Vector3.UP).length() > 0.7:
					next = at
					break
			_look(Vector3(next.x, _player.view.aim_origin().y, next.z))
		else:
			_look(foe.aim_point())
		_bot._key("forward", gap > 1.6)
		_bot._key("sprint", gap > 3.0)
		_bot._key("melee", gap < 2.4 and fmod(time, 0.5) < 0.1)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	_hands(true)

## Look at a point, hold forward, jump or dive as the water asks. True on arriving.
func _steer(goal: Vector3, within := 0.6, limit := 10.0) -> bool:
	var time := 0.0
	var best := INF
	var still := 0.0
	while time < limit and not dead:
		var to := goal - _player.global_position
		var flat := Vector2(to.x, to.z).length()
		if flat < within and absf(to.y) < 1.6:
			break
		var eye := _player.view.aim_origin()
		_look(Vector3(goal.x, eye.y - 0.1 * flat, goal.z))
		_bot._key("forward", flat > within * 0.6 and absf(wrapf(atan2(-to.x, -to.z) - _player.view.yaw, -PI, PI)) < 0.8)
		if flat < best - 0.1:
			best = flat
			still = 0.0
		still += 1.0 / 60.0
		var hop := still > 0.4 and fmod(still, 0.6) < 0.15 and not _player.motor.mode == PlayerMotor.Mode.MANTLE
		_bot._key("jump", _swim.under and to.y > 0.3 or hop)
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	var off := goal - _player.global_position
	return Vector2(off.x, off.z).length() < within + 0.4 and absf(off.y) < 2.0

## Whatever has come is dealt with before going on.
func _settle() -> void:
	var time := 0.0
	_hands(true)
	var alone := 0.0
	while _busy() and time < 60.0 and alone < 6.0 and not dead:
		alone = 0.0 if is_instance_valid(_bot._target) or _swimmer.waiting else alone + 1.0 / 60.0
		_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else _nearest_foe(_player.global_position)
		await _tick()
		time += 1.0 / 60.0
	_bot.goal = Vector3.INF
	_hands(false)

func _wait_tide(high: bool) -> void:
	var time := 0.0
	while time < 40.0 and not dead and (WorldFx.tide < 0.9 if high else WorldFx.tide > -0.9):
		await _tick()
		_idle = 0.0
		time += 1.0 / 60.0

func _stair(upto := STAIR.size(), from := 0) -> void:
	var i := from
	var tries := 0
	var tries_all := 0
	while i < upto and not dead:
		var leg: Array = STAIR[i]
		_aim_for(["leg %d" % i, "", leg[1]])
		if leg[0] == "nav":
			await _walk(leg[1], "leg %d" % i, 1.2)
			i += 1
			continue
		await _settle()
		# A fight may have carried one on into the second lock, or back into the first
		if _player.global_position.x < -53.0:
			await _off_the_shelf()
			i = 6
			continue
		if _in_lock() == 2 and i < 6:
			i = 6
			continue
		if _in_lock() == 1 and i > 3:
			i = 2
			continue
		# Ride the raft up, and leave it, or the ledge of the second lock, near the top of the tide
		if i in [3, 6]:
			await _wait_tide(true)
		if await _steer(leg[1], 0.8, 12.0) and (i != 2 or await _aboard()):
			_say("   leg %d of the stair, %s, tide %.1f, tries %d" % [i, _here(), WorldFx.tide, tries])
			i += 1
			tries = 0
			continue
		tries += 1
		_say("   leg %d missed: at %s, wanted %s, tide %.1f" % [i, _here(), leg[1], WorldFx.tide])
		if tries > 4:
			_block("leg %d of the drowned stair %s" % [i, leg[1]])
		if i == 3:
			i = 2
			tries_all += 1
			if tries_all > 4:
				_block("the first lock's ledge %s" % leg[1])
	_hands(true)

## Over the raft in the middle of a jump is not on it yet: one may slide off its far side.
func _aboard() -> bool:
	for k in 40:
		await _tick()
	var off := _player.global_position - (_level.get_node("Play/RaftStair") as Node3D).global_position
	return absf(off.y) < 0.4 and Vector2(off.x, off.z).length() < 1.75

## 1 and 2: in the water or on the bed of the first or the second lock, where a fight may leave one.
func _in_lock() -> int:
	var at := _player.global_position
	if at.x > -41.0 and at.x < -30.2 and at.y < 4.6 and at.z > 0.0 and at.z < 12.0:
		return 1
	return 2 if at.x > -53.0 and at.x < -39.0 and at.y < 9.2 and at.z > -20.0 and at.z < -7.6 else 0

## Out by the side one is going to: a stair at the shore side of the first, the raft at its far side, the high water in the second.
func _out_of_lock(goal: Vector3) -> void:
	_say("   in lock %d at %s, tide %.1f, going to %s" % [_in_lock(), _here(), WorldFx.tide, goal])
	_hands(false)
	for k in 6:
		_idle = 0.0
		if _in_lock() == 2:
			# From under the rim, by the open middle
			if _player.global_position.x < -49.0 or k > 0:
				await _steer(Vector3(-47, _player.global_position.y, -13), 0.8, 6.0)
			await _steer(Vector3(-46, 9.8, -6.0) if goal.z > -10.0 else Vector3(-46.3, 10.8, -21.5), 0.8, 45.0)
		elif goal.x > -34.0:
			await _steer(Vector3(-28.8, 3.65, 5.4), 0.6, 15.0)
		elif await _steer(STAIR[2][1], 0.8, 12.0):
			await _wait_tide(true)
			await _steer(STAIR[3][1], 0.8, 12.0)
		if not _in_lock():
			return
	_block("out of lock %d" % _in_lock())

const SHELF_OUT := [Vector3(-62, 9.9, -8), Vector3(-58.5, 7.4, -9.5), Vector3(-54.5, 5.8, -11.5), Vector3(-48.5, 6.4, -12.5)]

## A fight may carry one through the crawl to where the lance lies: back the same way.
func _off_the_shelf() -> void:
	for k in 5:
		_say("   on the lance's side of the crawl at %s" % _here())
		_idle = 0.0
		for p: Vector3 in SHELF_OUT:
			if p.x > _player.global_position.x or p == SHELF_OUT[0]:
				await _steer(p, 0.8, 8.0)
		if _player.global_position.x > -53.0 or dead:
			return
	_block("back out of the lance's crawl")

func _sides() -> void:
	await _walk(Vector3(21, 2.5, 37), "behind the low door")
	_say("   behind the low door, %s" % _here())
	await _walk(Vector3(17, 2, 8), "out of the low door again")
	_say("   out again, %s" % _here())
	await _stair(6)
	for leg: Array in [["in", [Vector3(-48.5, 6.4, -12.5), Vector3(-54.5, 5.8, -11.5), Vector3(-58.5, 7.4, -9.5), Vector3(-63, 9.9, -8), Vector3(-68, 9.9, -6.8)]],
			["out", SHELF_OUT]]:
		for k in 5:
			await _settle()
			await _wait_tide(false)
			var there := true
			for p: Vector3 in leg[1]:
				there = await _steer(p, 0.8, 8.0) and there
			_say("   the lance shelf, %s: %s, now %s, tide %.1f" % [leg[0], there, _here(), WorldFx.tide])
			if there:
				break
			if k == 4:
				_block("the lance shelf, way %s" % leg[0])
	await _stair(8, 6)
	_hands(true)

func _threads(rings := THREADS) -> void:
	var falls := 0
	var i := 0
	await _to_foot()
	while i < rings.size() and not dead:
		var stand: Vector3 = FOOT if i == 0 else rings[i - 1][1]
		await _settle()
		if _player.global_position.y < stand.y - 3.0:
			falls += 1
			_say("   fell to %s" % _here())
			if falls > 6:
				_block("the threads, hook %s" % rings[i][0])
			i = 0
			await _to_foot()
			continue
		if await _hook(rings[i][0], rings[i][1], stand):
			_say("   %s, now at %s, tide %.1f" % [rings[i][0], _here(), WorldFx.tide])
			i += 1
		else:
			_say("   %s missed, now at %s, tide %.1f" % [rings[i][0], _here(), WorldFx.tide])
			falls += 1
			if falls > 6:
				_block("the threads, hook %s" % rings[i][0])
	_say("   up the threads, %d misses" % falls)
	if rings == PERCHES:
		_hands(true)
		return
	# Over the lip, across the pool and up its beach
	for p: Vector3 in [Vector3(3.5, 16, -23.5), Vector3(6, 16, -27), Vector3(11.5, 16.6, -28), Vector3(16.6, 17.8, -28.6)]:
		var there := false
		for k in 4:
			there = there or await _steer(p, 0.9, 12.0)
		_say("   pool: at %s for %s, on floor %s, tide %.1f" % [_here(), p, _player.is_on_floor(), WorldFx.tide])
		if not there:
			_block("crossing the middle pool to %s" % p)
	_hands(true)

## The foot of the first thread is in the water, more or less of it: swim there or wade.
func _to_foot() -> void:
	_hands(false)
	for from: Vector3 in [Vector3(-1, 0, 4), Vector3(-6, 0, -2), FOOT]:
		for k in 4:
			if await _steer(Vector3(from.x, _player.global_position.y, from.z), 0.8, 12.0):
				break
			if k == 3:
				_block("swimming to the threads' foot, %s" % from)

func _hook(id: String, land: Vector3, stand: Vector3) -> bool:
	var point := _find(id) as Node3D
	var grapple := _player.arsenal.grapple
	if stand == FOOT:
		stand.y = _player.global_position.y
	var time := 0.0
	# Take aim from where one stands; if the ring does not answer there, step about the ledge
	while grapple.candidate() != point and time < 20.0 and not dead:
		_look(point.global_position)
		await _tick()
		time += 1.0 / 60.0
		if fmod(time, 2.0) < 1.0 / 60.0:
			var turn := time * 2.4
			await _steer(stand + Vector3(cos(turn), 0, sin(turn)) * 0.8, 0.3, 1.5)
	if grapple.candidate() != point:
		_say("   %s does not answer from %s" % [id, _here()])
		return false
	_bot._key("grapple", true)
	await _tick()
	await _tick()
	_bot._key("grapple", false)
	time = 0.0
	var flown := false
	while time < 6.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		var hauled := _player.motor.mode == PlayerMotor.Mode.HOOK
		flown = flown or hauled
		if not flown or hauled:
			continue
		var off := (land - _player.global_position) * Vector3(1, 0, 1)
		var want := off - _player.velocity * Vector3(1, 0, 1) * 0.35
		_look(Vector3(land.x, _player.view.aim_origin().y - off.length() * 0.5, land.z))
		var ahead := want.dot(_player.view.forward())
		_bot._key("forward", ahead > 0.3)
		_bot._key("back", ahead < -0.3)
		_bot._key("jump", ahead > 0.3 and land.y > _player.global_position.y + 0.3)
		if (_player.is_on_floor() or _swim.afloat) and off.length() < 1.6:
			break
	_bot.release_all()
	for i in 20:
		await _tick()
	return absf(_player.global_position.y - land.y) < 2.2
