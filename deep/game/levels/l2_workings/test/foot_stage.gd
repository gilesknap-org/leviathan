extends "res://levels/l2_workings/test/walk_stage.gd"
# See foot.gd. walk_stage.gd is the quick walk, with helping hands; this one has none.

const Legs := preload("res://levels/l2_workings/test/legs.gd")
const PATIENCE := 60.0

var legs: Legs
var me: Player
var lvl: Level
var blocked := false
## retry=1, with mortal=1: a death is told and the walk goes on from the last save. More than so many at one save is a failure.
const LIVES := 6
var _deaths_at := {}
var _at := Vector3.INF

func play(args: PackedStringArray) -> void:
	var opt := {seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://foot_l2_%s.json" % opt.seed
	SaveFile.erase()
	seed(int(opt.seed))
	Game.level_id = &"l2_workings"
	var kit := Loadout.new()
	kit.weapons.append_array([&"spanner", &"rivet_gun"])
	kit.loaded = {rivet_gun = 12}
	kit.reserve = {rivets = 48}
	kit.injectors = 2
	kit.flares = 2
	kit.current = &"rivet_gun"
	Game.loadout = kit
	get_tree().change_scene_to_file("res://levels/l2_workings/l2_workings.tscn")
	for i in 20:
		await get_tree().physics_frame
	_into_the_level(opt)
	Game.checkpoint_reached.connect(func() -> void: print("FOOT   %5.0fs saved %s, hp %d" % [clock, Game.checkpoint_id, me.health]))
	var i := 0
	while i < STEPS.size():
		var step: Array = STEPS[i]
		if step[0] == "switchyard":
			await _yard_puzzle()
		elif step[0] == "lift":
			await _ride()
		else:
			await _to(step[0], step[1])
			# After a death it may be done already, and in the save
			if step[2] and not blocked and lvl.has_node("Play/" + step[2]) and not (deaths and step[3] and Game.flag(step[3])):
				await _by_hand(lvl.get_node("Play/" + step[2]), step[0], step[1])
			if step[3] and not blocked and not Game.flag(step[3]):
				# Some are set by scenes that take a moment
				await _until(func() -> bool: return bool(Game.flag(step[3])), 8.0)
				if not Game.flag(step[3]):
					_block("%s: flag %s never came" % [step[0], step[3]])
		if _dead and await _back_to_the_save(step[0], opt):
			i = _resume(0)
			print("FOOT   %5.0fs BACK at the save '%s' after death %d, on to '%s'" % [clock, Game.checkpoint_id, deaths, STEPS[i][0]])
			continue
		if blocked:
			break
		print("FOOT %5.0fs %s" % [clock, step[0]])
		i += 1
	fell_short = blocked or not lvl.finished
	print("FOOT end %.0fs, %s, stepped aside %d times, deaths %d %s" % [clock, "FINISHED" if lvl.finished else "NOT FINISHED", legs.fumbles, deaths, _deaths_at])

## This level's player, and new legs for them: at the start, and after each death.
func _into_the_level(opt: Dictionary) -> void:
	lvl = Game.level
	me = lvl.player
	me.invulnerable = not opt.has("mortal")
	_dead = false
	blocked = false
	_at = Vector3.INF
	me.died.connect(func(hit: Hit) -> void:
		print("FOOT   %5.0fs DIED at %s to %s" % [clock, me.global_position.snapped(Vector3.ONE * 0.1), (hit.source.get("id") if hit.source is Enemy else hit.source.name) if is_instance_valid(hit.source) else str(hit.kind)])
		_dead = true
		blocked = true)
	for zone: EncounterZone in lvl.find_children("*", "EncounterZone", true, false):
		zone.started.connect(_began.bind(zone))
		zone.completed.connect(func() -> void: print("FOOT   %5.0fs won %s" % [clock, zone.name]))
	legs = Legs.new()
	legs.setup(me, &"competent", int(opt.seed) + deaths)
	add_child(legs)

## False if this was the end of the walk.
func _back_to_the_save(title: String, opt: Dictionary) -> bool:
	if not opt.has("retry"):
		return false
	deaths += 1
	var save := Game.checkpoint_id
	_deaths_at[save] = _deaths_at.get(save, 0) + 1
	if _deaths_at[save] > LIVES:
		print("FOOT BLOCK %5.0fs died %d times after the save %s, the last time on the way to '%s'" % [clock, _deaths_at[save], save, title])
		return false
	legs.release_all()
	legs.queue_free()
	_want = null
	_passed.clear()
	await get_tree().create_timer(2.0).timeout
	await Game.retry()
	for i in 20:
		await get_tree().physics_frame
	_into_the_level(opt)
	return true

func _block(what: String) -> void:
	# Whoever is dead goes back to the save, and is not stuck
	if _dead:
		return
	blocked = true
	print("FOOT BLOCK %5.0fs at %s: %s" % [clock, me.global_position.snapped(Vector3.ONE * 0.1), what])

## One frame. Anything that puts the player elsewhere is the game's doing, and noted. Shut doors in the way are opened by the handle.
func _frame() -> void:
	await get_tree().physics_frame
	clock += 1.0 / Engine.physics_ticks_per_second
	if me.global_position.distance_to(_at) > 2.0 and _at != Vector3.INF:
		print("FOOT   %5.0fs the game puts the player at %s, from %s%s" % [clock, me.global_position.snapped(Vector3.ONE * 0.1), _at.snapped(Vector3.ONE * 0.1), " (scene)" if Story.in_cutscene else ""])
	_at = me.global_position

func _until(what: Callable, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not _dead and not what.call():
		await _frame()
		if not Story.in_cutscene:
			left -= 1.0 / Engine.physics_ticks_per_second

func _flat(a: Vector3) -> float:
	return ((a - me.global_position) * Vector3(1, 0, 1)).length()

func _doors() -> bool:
	for door: Door in lvl.find_children("*", "Door", true, false):
		if door.is_open or _flat(door.global_position) > 2.2 or absf(door.global_position.y - me.global_position.y) > 2.0:
			continue
		var handle: Node3D = door._handles[0] if door._handles[0].use_point().distance_to(me.global_position) < door._handles[1].use_point().distance_to(me.global_position) else door._handles[1]
		legs.stare = handle.use_point()
		if is_instance_valid(me.interact.target) and me.interact.target.get_parent() == door and not door.sealed and not legs._tap.has("use"):
			legs.tap("use", 0.12)
		return true
	return false

func _began(zone: EncounterZone) -> void:
	print("FOOT   %5.0fs fight %s" % [clock, zone.name])
	# Who is left when it drags on: a fight that cannot end keeps doors shut
	while is_instance_valid(zone) and not zone.done and is_inside_tree():
		await get_tree().create_timer(40.0, false).timeout
		if not is_instance_valid(zone) or zone.done:
			return
		for e: Enemy in zone._alive:
			var ground := NavigationServer3D.map_get_closest_point(e.get_world_3d().navigation_map, e.global_position)
			print("FOOT   %5.0fs %s still has %s at %s, %.1f m off the paths; player at %s" % [clock, zone.name, e.name, e.global_position.snapped(Vector3.ONE * 0.1), ground.distance_to(e.global_position), me.global_position.snapped(Vector3.ONE * 0.1)])

## Walk to a place by the paths, `straight` where there are none.
func _to(title: String, goal: Vector3, near := 2.0, straight := false) -> void:
	var best := INF
	var waited := 0.0
	while not blocked:
		await _frame()
		if Story.in_cutscene:
			continue
		if not _doors():
			legs.stare = Vector3.INF
		legs.straight = goal if straight else Vector3.INF
		legs.goal = goal if straight else _errand(me, legs, goal, 1.0 / Engine.physics_ticks_per_second)
		if _flat(goal) < near and absf(goal.y - me.global_position.y) < 1.8:
			break
		var left := _left(goal)
		if left < best - 1.0 or is_instance_valid(legs._target) or legs.goal != goal:
			best = minf(best, left)
			waited = 0.0 if left < best + 1.0 else waited
		# Going back for rivets is not being stuck; _errand gives each thing seven seconds, once
		waited += 0.0 if is_instance_valid(legs._target) or legs.goal != goal else 1.0 / Engine.physics_ticks_per_second
		if waited > PATIENCE:
			_block("on the way to %s %s, %.1f m of path left" % [title, goal, left])
	legs.straight = Vector3.INF

func _left(goal: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(me.get_world_3d().navigation_map, me.global_position, goal, true, 5)
	var far := 0.0
	for i in range(1, path.size()):
		far += path[i].distance_to(path[i - 1])
	return far + (path[-1].distance_to(goal) if path else me.global_position.distance_to(goal))

## Walk up to it, look at it, and press the key when the prompt is there.
func _by_hand(thing: Node3D, title: String, from := Vector3.INF) -> void:
	var done := [false]
	if thing.has_signal(&"used"):
		thing.connect(&"used", func(_p: Variant = null) -> void: done[0] = true, CONNECT_ONE_SHOT)
	var point: Vector3 = thing.use_point() if thing.has_method(&"use_point") else thing.global_position
	var time := 0.0
	while not done[0] and is_instance_valid(thing) and thing.is_inside_tree() and not blocked:
		if thing is Pickup and thing.is_queued_for_deletion():
			break
		point = thing.use_point() if thing.has_method(&"use_point") else thing.global_position
		legs.stare = point
		legs.straight = point if _flat(point) > 1.2 and _flat(point) < 4.0 else Vector3.INF
		legs.goal = point if _flat(point) > 1.2 else Vector3.INF
		if me.interact.target == thing and not legs._tap.has("use"):
			legs.tap("use", float(thing.get("hold_time")) + 0.12 if thing.get("hold_time") else 0.12)
		await _frame()
		if Story.in_cutscene:
			continue
		time += 1.0 / Engine.physics_ticks_per_second
		# Round the back of it, or too close: step back to where one uses it from
		if from != Vector3.INF and fmod(time, 5.0) > 4.98:
			legs.stare = Vector3.INF
			await _to(title, from, 0.8)
		if time > PATIENCE:
			_block("%s: no prompt for %s at %s; in view is %s" % [title, thing.name, point.snapped(Vector3.ONE * 0.1), me.interact.target])
	legs.stare = Vector3.INF
	legs.straight = Vector3.INF
	if not blocked:
		print("FOOT   %5.0fs used %s from %s" % [clock, title, me.global_position.snapped(Vector3.ONE * 0.1)])

func _yard_puzzle() -> void:
	var door := lvl.get_node("Play/SwitchyardDoor") as Door
	await _to("switchyard", Vector3(37.4, 0, 47), 1.2)
	legs.goal = Vector3.INF
	var time := 0.0
	var alone := 0.0
	while not door.is_open and not blocked:
		_doors()
		if is_instance_valid(legs._target):
			alone = 0.0
		else:
			# Spat at from behind a person turns round; the walker, whom nothing hurts, goes and looks after a while
			alone += 1.0 / Engine.physics_ticks_per_second
			var foes := get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting())
			foes.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.flat_distance(me.global_position) < b.flat_distance(me.global_position))
			legs.goal = (foes[0] as Enemy).global_position if door.sealed and alone > 6.0 and foes else Vector3(37.8, 0, 47)
		await _frame()
		time += 1.0 / Engine.physics_ticks_per_second
		if time > 180.0:
			_block("the Switchyard door stays shut, sealed %s" % door.sealed)
	await _until(func() -> bool: return false, 1.0)
	for spot: Vector3 in [Vector3(38.4, 0, 47), Vector3(40.6, 0, 47), Vector3(42.9, 0.6, 47)]:
		await _to("switchyard levers", spot, 0.4, true)
	legs.calm = true
	var puzzle := (lvl.get_node("Play/Puzzle_switchyard") as PuzzleRoom).get_child(0) as QuietPuzzle
	var moves := 0
	time = 0.0
	while not puzzle.is_solved and not blocked:
		legs.goal = Vector3.INF
		var move := puzzle.next_move()
		if move:
			var piece: PuzzlePiece = move[0]
			var was := [piece.value, puzzle.get("busy")]
			var tries := 0.0
			while not blocked and piece.value == was[0] and puzzle.get("busy") == was[1] and not puzzle.is_solved:
				if me.controlled and me.global_position.y < 0.4 and not is_instance_valid(legs._target):
					await _back_to_levers()
				var point := piece.global_transform * piece.box.get_center()
				legs.stare = point
				legs.straight = point if _flat(point) > 1.5 else Vector3.INF
				legs.goal = legs.straight
				if puzzle.aimed == piece and me.interact.target == piece and not legs._tap.has("use"):
					legs.tap("use", 0.08)
				await _frame()
				tries += 1.0 / Engine.physics_ticks_per_second
				if tries > PATIENCE:
					_block("Switchyard: %s does not answer; aimed at %s, in view %s" % [piece.name, puzzle.aimed, me.interact.target])
			moves += 1
		await _frame()
		time += 1.0 / Engine.physics_ticks_per_second
		if time > 420.0:
			_block("Switchyard not solved after %d moves" % moves)
	print("FOOT   %5.0fs Switchyard solved by hand in %d moves" % [clock, moves])
	legs.stare = Vector3.INF
	legs.calm = false
	await _until(func() -> bool: return not me.controlled, 3.0)
	await _until(func() -> bool: return me.controlled, 20.0)
	for spot: Vector3 in [Vector3(42.9, 0.6, 47), Vector3(40.6, 0, 47), Vector3(38.2, 0, 47), Vector3(36.0, 0, 46.4)]:
		await _to("out of the switchyard", spot, 0.5, true)

## Driven off the platform: round the end of it and up the steps again.
func _back_to_levers() -> void:
	print("FOOT   %5.0fs off the platform at %s; back to the levers" % [clock, me.global_position.snapped(Vector3.ONE * 0.1)])
	legs.stare = Vector3.INF
	var end := 42.7 if me.global_position.z < 47.0 else 51.3
	if me.global_position.x > 42.0:
		await _to("round the platform", Vector3(me.global_position.x, 0, end), 0.5, true)
		await _to("round the platform", Vector3(40.9, 0, end), 0.5, true)
	for spot: Vector3 in [Vector3(40.9, 0, 47), Vector3(42.9, 0.6, 47)]:
		await _to("switchyard levers", spot, 0.4, true)

func _ride() -> void:
	var lift: WorkingsLift = lvl.get_node("Play/Lift")
	var lever: Interactable = lvl.find_child("LiftLever", true, false)
	var tries := 0
	while lift.stop == 0 and not blocked:
		tries += 1
		await _to("lift", Vector3(0, 0, 4.4), 1.0)
		await _to("onto the lift", Vector3(0.6, 0, 1.0), 0.5, true)
		await _by_hand(lever, "lift lever")
		legs.goal = Vector3.INF
		await _until(func() -> bool: return not lift.moving, 90.0)
		if tries > 6:
			_block("knocked off the lift six times")
	print("FOOT   %5.0fs lift floor, after %d pulls" % [clock, tries])
	await _until(func() -> bool: return not Story.in_cutscene and me.controlled, 60.0)
	await _to("off the lift", Vector3(0, -36, 1.0), 0.6, true)
	await _to("off the lift", Vector3(0, -36, 4.6), 0.6, true)
	var fight: EncounterZone = lvl.get_node("Play/FightForeman")
	if not fight.running and not fight.done:
		await _to("the Foreman", Vector3(0, -36, 9.5))
	var time := 0.0
	while not fight.done and not blocked:
		await _frame()
		if Story.in_cutscene:
			continue
		time += 1.0 / Engine.physics_ticks_per_second
		legs.goal = _errand(me, legs, _boss_at(), 1.0 / Engine.physics_ticks_per_second)
		if time > 420.0:
			_block("the Foreman's fight does not end, running %s" % fight.running)
	print("FOOT   %5.0fs Foreman beaten" % clock)
	await _until(func() -> bool: return lever.enabled and not Story.in_cutscene and me.controlled, 60.0)
	await _to("back to the lift", Vector3(0, -36, 4.6), 1.0)
	await _to("onto the lift", Vector3(0.6, -36, 1.0), 0.5, true)
	await _by_hand(lever, "lift lever")
	legs.goal = Vector3.INF
	await _until(func() -> bool: return lvl.finished, 60.0)
	if not lvl.finished:
		_block("the lift went, the level did not end")
