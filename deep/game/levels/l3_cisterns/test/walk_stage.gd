extends Node
# Each part starts somewhere and is a list of: go (steer straight at a point; jumps when stuck, dives or rises when afloat),
# nav (follow the walkable mesh), tide (wait for "low", "high", "rising"), raft (get on it, from open water beside it, and ride it up), hook (grapple to a point), use, wait, look.

const PARTS := {
	swim = [["at", Vector3(0, 6.2, 18), 0], ["go", Vector3(0, 1, 8)], ["tide", "high"], ["go", Vector3(0, 1.2, 5)], ["go", Vector3(-4.5, .6, 7.5), 8], ["wait", 4.0]],
	dive = [["at", Vector3(4, 1.5, 6), 0], ["tide", "high"], ["go", Vector3(4, -1.6, 4), 14, "dive"], ["wait", 2.0], ["go", Vector3(12, 2.0, 12), 12]],
	stair = [["at", Vector3(-24, 3.2, 5), 90], ["go", Vector3(-31, 3.8, 6)], ["tide", "high"], ["raft", "RaftStair", Vector3(-34.5, 2.2, 5.2)], ["go", Vector3(-40.4, 5.8, 2.0), 8], ["go", Vector3(-44, 7.8, -.5)], ["go", Vector3(-46, 9.8, -7)],
		["tide", "high"], ["go", Vector3(-46, 9.4, -13), 8], ["go", Vector3(-46.3, 10.8, -22), 10], ["nav", Vector3(-15, 17.8, -29), 30]],
	lock2 = [["at", Vector3(-46, 9.9, -7), 0], ["tide", "high"], ["go", Vector3(-46, 9.4, -13), 8], ["go", Vector3(-46.3, 10.8, -22), 10], ["nav", Vector3(-15, 17.8, -29), 30]],
	stairlow = [["at", Vector3(-31, 3.9, 6), 90], ["tide", "low"], ["go", Vector3(-35.5, .3, 6), 6], ["go", Vector3(-37.9, 1.6, 4.4), 8], ["wait", 14.0], ["go", Vector3(-40.4, 5.8, 2.0), 10]],
	siphon = [["at", Vector3(-46, 9.9, -7), 0], ["tide", "low"], ["go", Vector3(-48.5, 6.4, -12.5), 6], ["go", Vector3(-54.5, 5.8, -11.5), 6], ["go", Vector3(-58.5, 7.4, -9.5), 6], ["go", Vector3(-63, 9.9, -8), 8], ["go", Vector3(-68.6, 9.9, -6.8), 6], ["go", Vector3(-62, 9.9, -8), 6], ["go", Vector3(-54.5, 5.8, -11.5), 9, "dive"], ["go", Vector3(-46, 9.0, -13), 12]],
	threads = [["at", Vector3(-4, 6.2, 18), 0], ["at", Vector3(-7, 1.0, -8), 0], ["tide", "high"], ["hook", "HookFirst", Vector3(-8.5, 5.2, -13)], ["at", Vector3(-8.5, 5.4, -13), 0], ["hook", "HookSecond", Vector3(10, 10.4, -9.5)], ["at", Vector3(10, 10.5, -9.5), 0], ["hook", "HookLip", Vector3(3, 15.8, -21)]],
	perches = [["at", Vector3(10, 10.5, -9.5), 0], ["hook", "HookPerch", Vector3(-12.2, 12.9, -.5)], ["at", Vector3(-12.2, 13, -.5), 0], ["hook", "HookPerchBack", Vector3(-10, 17.8, -21)], ["at", Vector3(-12.2, 13, -.5), 0], ["hook", "HookWindow", Vector3(-15, 21.5, -4.4)], ["at", Vector3(-15, 21.7, -4.4), 0], ["hook", "HookLedge", Vector3(-14.4, 27, 7.5)],
		["at", Vector3(-14.2, 27.1, 7.4), 0], ["hook", "HookLight", Vector3(0, 25.4, 0)], ["at", Vector3(8, 1, -12), 0], ["tide", "low"], ["hook", "HookHollow", Vector3(13.5, 1.75, -21.5)]],
	hollow = [["at", Vector3(8, 1.0, -14), 0], ["tide", "high"], ["go", Vector3(11.3, 1.0, -17.2), 8], ["go", Vector3(13.5, 1.8, -21.5), 8]],
	choir = [["at", Vector3(17, 2.1, 5), -90], ["nav", Vector3(38, 3.4, 6)], ["nav", Vector3(28.4, 8.4, -18), 20], ["nav", Vector3(34.5, 11, -31), 20], ["nav", Vector3(25, 15, -45), 20], ["nav", Vector3(13, 17.8, -31), 20]],
	lake = [["at", Vector3(0, 22.4, 100), 0], ["go", Vector3(0, 23.2, 90)], ["at", Vector3(-22, 22.4, 104), 0], ["go", Vector3(-20, 23.2, 93)], ["at", Vector3(20, 22.4, 104), 0], ["go", Vector3(18, 23.2, 93)]],
	pipe = [["at", Vector3(45.5, 5.1, -11), -90], ["nav", Vector3(58, 6.3, -18), 14], ["use", "Answer"], ["wait", 4.0]],
	ribs = [["at", Vector3(-13.5, 17.9, -28), 90], ["nav", Vector3(-28.6, 24.4, 4), 30], ["nav", Vector3(-9, 33.2, 28.4), 30], ["nav", Vector3(21, 33.4, 27), 30]],
	camp = [["at", Vector3(0, 17.9, -33), 0], ["nav", Vector3(2.5, 17.9, -45), 15]],
	poolout = [["at", Vector3(5, 15.2, -26), 0], ["nav", Vector3(13, 17.8, -30.5), 14], ["at", Vector3(-3, 31.2, 22), 0], ["nav", Vector3(8, 33.2, 22), 14]],
	corner = [["at", Vector3(12.5, 15.2, -29.8), 0], ["tide", "low"], ["nav", Vector3(0, 17.8, -34), 12], ["at", Vector3(12.5, 15.2, -29.8), 0], ["tide", "high"], ["nav", Vector3(0, 17.8, -34), 12], ["at", Vector3(26.3, 22, 104.8), 0], ["nav", Vector3(3, 23.2, 90), 25]],
	drain = [["at", Vector3(0, 33.3, 28), 0], ["tide", "low"], ["go", Vector3(-3, 31.5, 23), 8], ["go", Vector3(-7, 30.4, 24), 8, "dive"], ["go", Vector3(-7, 26.4, 24), 8, "dive"], ["go", Vector3(-4, 26.4, 28.5), 8, "dive"], ["go", Vector3(1.4, 27.1, 33), 8], ["nav", Vector3(-12.6, 29.1, 11.0), 14], ["go", Vector3(-13.9, 27, 7.8), 5], ["nav", Vector3(-24, 27.2, 14), 12]],
	lowdoor = [["at", Vector3(0, .4, 6), 180], ["tide", "low"], ["nav", Vector3(21, 2.5, 37), 15]],
	lab = [["at", Vector3(20, 33.6, 27), 180], ["nav", Vector3(23, 33.4, 19), 14], ["cards"], ["wait", 6.0], ["nav", Vector3(29.0, 33.4, 32.2), 15], ["scene", 60.0], ["wait", 1.0], ["pos"], ["use", "Fork"], ["wait", 1.0], ["use", "Strike"], ["wait", 15.0], ["nav", Vector3(8, 23.2, 84), 40]],
	cardroom = [["at", Vector3(23, 33.6, 21.6), 0], ["go", Vector3(23, 33.4, 19.0), 5], ["pos"], ["go", Vector3(23, 33.4, 16.4), 5], ["pos"], ["go", Vector3(20.9, 33.4, 15.8), 5], ["go", Vector3(21.1, 33.4, 13.5), 5], ["pos"], ["go", Vector3(25.1, 33.4, 13.5), 6],
		["go", Vector3(25.1, 33.4, 15.6), 6], ["go", Vector3(23, 33.4, 16.6), 6], ["solve", "cards", 60.0], ["go", Vector3(23, 33.4, 21.4), 6], ["pos"], ["names"], ["nav", Vector3(29.0, 33.4, 32.2), 20], ["scene", 60.0], ["wait", 1.0], ["story"]],
	lockroom = [["at", Vector3(1.8, 18.2, -50.6), 0], ["go", Vector3(1.8, 17.9, -53.6), 5], ["pos"], ["go", Vector3(1.8, 17.9, -56.6), 5], ["pos"], ["go", Vector3(1.8, 17.9, -62.6), 6], ["go", Vector3(-3.6, 17.9, -62.7), 6], ["pos"], ["go", Vector3(1.8, 17.9, -62.4), 6], ["solve", "locks", 200.0],
		["go", Vector3(1.8, 17.9, -56.0), 6], ["go", Vector3(1.8, 17.9, -50.8), 6], ["pos"], ["story"]],
	saves = [["tide", "high"], ["saves"]],
	sills = [["sills"]],
	shore = [["at", Vector3(18.6, 2.2, 5.6), -91], ["nave", 60.0]],
	copies = [["at", Vector3(25.0, 33.5, 25.3), 0], ["wait", 1.0], ["use", "CopyHere"], ["wait", 6.0], ["use", "CopyHello"], ["nav", Vector3(24.8, 33.4, 25.0), 2]],
	eyescene = [["flag", "l3_wall_open"], ["at", Vector3(4, 23.6, 90), 180], ["wait", 1.0], ["reveal"], ["scene", 90.0], ["wait", 2.0], ["look", "Eye"], ["film", 19.0], ["wait", 2.0], ["finished"]],
	eye = [["flag", "l3_wall_open"], ["at", Vector3(9, 23.6, 80), 180], ["nav", Vector3(4, 23.2, 91), 10], ["stand", 110.0], ["scene", 90.0], ["wait", 9.0], ["finished"]],
}

var opt := {parts = "swim"}
var player: Player
var level: Level
var clock := 0.0
var _shot := 0
var _hurt := 0.0
var _keys := {}

func play(args: PackedStringArray) -> void:
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://walk_l3.json"
	SaveFile.erase()
	Game.level_id = &"l3_cisterns"
	get_tree().change_scene_to_file("res://levels/l3_cisterns/l3_cisterns.tscn")
	for i in 20:
		await get_tree().physics_frame
	level = Game.level
	player = level.player
	player.invulnerable = opt.has("calm")
	player.died.connect(func(hit: Hit) -> void: print("WALK   died of %s at %s" % [hit.kind, _at()]))
	Story.line_started.connect(func(id: StringName) -> void: print("WALK   %.1f s line %s" % [clock, id]))
	Game.secret_found.connect(func(title: String, found: int, total: int) -> void: print("WALK   secret %s, %d of %d" % [title, found, total]))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: print("WALK   %.1f s fight %s, hp %d" % [clock, zone.name, player.health]))
		zone.completed.connect(func() -> void: print("WALK   %.1f s won %s, hp %d" % [clock, zone.name, player.health]))
	for part: String in String(opt.parts).split(","):
		print("WALK == %s" % part)
		for step: Array in PARTS[part]:
			if not await _step(step):
				print("WALK !! %s failed at %s, wanted %s" % [part, _at(), step])
				break
	print("WALK end")

func _at() -> Vector3:
	return player.global_position.snapped(Vector3.ONE * 0.1)

func _tick() -> void:
	await get_tree().physics_frame
	clock += 1.0 / Engine.physics_ticks_per_second
	if opt.has("empty"):
		for e in get_tree().get_nodes_in_group(&"enemy"):
			e.queue_free()

func _press(action: StringName, on: bool) -> void:
	if _keys.get(action, false) != on:
		_keys[action] = on
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)

func _still() -> void:
	for a: StringName in _keys.keys():
		_press(a, false)

func _step(step: Array) -> bool:
	match step[0]:
		"at":
			player.global_position = step[1]
			player.velocity = Vector3.ZERO
			player.view.set_facing(deg_to_rad(step[2]), 0.0)
			player.reset_physics_interpolation()
			await _wait(0.3)
		"wait": await _wait(step[1])
		"pos": print("WALK   now at %s ground %s hp %d" % [_at(), player.motor.on_ground, player.health])
		"flag": Game.set_flag(StringName(step[1]))
		"tide":
			var t := WorldFx.current
			var want: float = {low = 24.0, high = 5.5, rising = 34.0}[step[1]]
			t.time = floorf(t.time / 36.0) * 36.0 + want
			await _wait(0.2)
		"go", "nav": return await _go(step)
		"raft": return await _ride(step[1], step[2])
		"hook": return await _hook(step[1], step[2])
		"solve":
			# By its own next move, as Tully would
			var puzzle: QuietPuzzle = (level.get_node("Play/Puzzle_" + step[1]) as PuzzleRoom).get_child(0)
			var time := 0.0
			puzzle.solve()
			while not Game.flag(StringName("puzzle_" + step[1])) and time < step[2]:
				await _tick()
				time += 1.0 / 60.0
			print("WALK   %s solved %s in %.0f s, objective '%s'" % [step[1], puzzle.is_solved, time, Game.objective])
			await _wait(3.0)
			return puzzle.is_solved
		"nave":
			# How much of its round the one in the nave can be seen from here
			var who := level.get_node("Play/Nave").find_children("*", "Enemy", false, false)[0] as Enemy
			var seen := 0
			var ticks := int(step[1] * 60.0)
			for i in ticks:
				await _tick()
				var ray := PhysicsRayQueryParameters3D.create(player.eye_position(), who.aim_point(), Layers.WORLD)
				if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					seen += 1
					if seen % 180 == 30:
						await _picture("nave")
			print("WALK   the nave's stalker in plain view %d%% of %d s, now %s, hunting %s" % [100 * seen / ticks, step[1], who.global_position.snapped(Vector3.ONE * 0.1), who.is_hunting()])
			return seen > 0
		"sills":
			# Bots step over a trench, so measure it: the floor from 3.5 m outside each puzzle's door to 1 m inside, along three lines
			var space := player.get_world_3d().direct_space_state
			var good := true
			for room: PuzzleRoom in level.find_children("*", "PuzzleRoom", true, false):
				for x: float in [-0.6, 0.0, 0.6]:
					var before := NAN
					var most := 0.0
					var worst := 0.0
					var door_low := 0.0
					for i in 91:
						var z := 3.5 - i * 0.05
						var at := room.to_global(Vector3(x, 0.6, z))
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.0, Layers.WORLD))
						var y: float = hit.position.y - room.global_position.y if hit else -9.0
						if not is_nan(before) and absf(y - before) > most:
							most = absf(y - before)
							worst = z
						before = y
						if z < 0.55:
							door_low = minf(door_low, y)
					good = good and most < 0.12 and door_low > -0.05
					print("WALK   %s door at %+.1f m: greatest step %.2f m, %.2f m out; lowest at the threshold %.2f" % [room.id, x, most, worst, door_low])
			return good
		"saves":
			# Where each save puts you down: on dry ground, with open floor ahead
			var swim: CisternSwim = level.find_children("*", "CisternSwim", true, false)[0]
			for c: Checkpoint in level.find_children("*", "Checkpoint", true, false):
				var there := c.spawn_transform()
				player.global_transform = Transform3D(Basis.IDENTITY, there.origin)
				player.velocity = Vector3.ZERO
				player.view.set_facing(there.basis.get_euler().y, 0.0)
				player.reset_physics_interpolation()
				await _wait(0.8)
				var fell := there.origin.y - player.global_position.y
				_press(&"move_forward", true)
				for i in 60:
					await _tick()
				_still()
				print("WALK   save %-12s fell %.2f, ground %s, afloat %s, one second ahead %.1f m" % [c.name, fell, player.motor.on_ground, swim.afloat, player.global_position.distance_to(there.origin)])
		"names":
			for title: String in ["Wall", "Vance", "Fork", "HandLight", "PlayerStart", "Scatter_kelp*", "WallRim*"]:
				var first := level.find_child(title, true, false)
				var astray := level.find_children(title, "", true, false).filter(func(n: Node) -> bool: return get_tree().get_nodes_in_group(&"quiet_puzzle").any(func(q: Node) -> bool: return q.is_ancestor_of(n)))
				print("WALK   %s is %s, %d of that name inside a puzzle" % [title, level.get_path_to(first) if first else "missing", astray.size()])
		"story":
			print("WALK   objective '%s', found %s, cards %s, locks %s, in scene %s" % [Game.objective, Game.flag(&"l3_found"), Game.flag(&"puzzle_cards"), Game.flag(&"puzzle_locks"), Story.in_cutscene])
		"cards":
			var room: PuzzleRoom = level.find_child("Puzzle_cards", true, false)
			var there := (room.get_child(0) if room.built() else room.get_node("Switch")) as Node3D
			if there.has_method("solve"):
				there.call("solve")
			else:
				(there as Interactable).use(player)
			await _wait(2.0)
			print("WALK   cards %s, objective %s" % [Game.flag(&"puzzle_cards"), Game.objective])
		"film":
			for i in int(step[1]):
				await _wait(1.0)
				await _picture("film%02d" % i)
				print("WALK   %02d at %s" % [i, _at()])
		"reveal":
			(level.get_node("Play/Finale") as CisternFinale)._player = player
			(level.get_node("Play/Finale") as CisternFinale).reveal()
		"look":
			var off: Vector3 = level.get_node("Play/" + step[1]).global_position - player.view.aim_origin()
			player.view.set_facing(atan2(-off.x, -off.z), 0.1)
			await _wait(0.1)
			await _picture("look")
		"use": return await _use(step[1])
		"scene":
			var time := 0.0
			while not Story.in_cutscene and time < 12.0:
				await _tick()
				time += 1.0 / 60.0
			if not Story.in_cutscene:
				return false
			time = 0.0
			while Story.in_cutscene and time < step[1]:
				await _tick()
				time += 1.0 / 60.0
				if fmod(time + 0.5, 3.0) < 0.016:
					await _picture("scene%02d" % int(time))
			print("WALK   scene took %.1f s" % time)
			return not Story.in_cutscene
		"stand":
			var time := 0.0
			var finale: CisternFinale = level.get_node("Play/Finale")
			while not Story.in_cutscene and time < step[1]:
				await _tick()
				time += 1.0 / 60.0
				if fmod(time, 8.0) < 0.017:
					var all := get_tree().get_nodes_in_group(&"enemy")
					print("WALK   stand %.0f s, %d runners, %d enemies, hp %d, at %s" % [finale.time, finale._runners.size(), all.size(), player.health, _at()])
					await _picture("stand%02d" % int(time))
					if opt.has("quick") and time > 23.0:
						finale.time = maxf(finale.time, CisternFinale.LENGTH - 2.0)
				var near: Enemy
				for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
					if e.alive and e.global_position.z > 75.0 and (not near or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position)):
						near = e
				if near:
					var off := near.aim_point() - player.view.aim_origin()
					player.view.set_facing(atan2(-off.x, -off.z), 0.0)
				if opt.has("kill") and fmod(time, 1.0) < 0.017:
					for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
						if e.alive and e not in finale._runners:
							e.take_hit(Hit.make(40.0, &"bullet", player, e.aim_point(), Vector3.UP))
			return Story.in_cutscene
		"finished":
			print("WALK   finished %s revealed %s" % [level.finished, Game.flag(&"revealed")])
	return true

func _wait(time: float) -> void:
	_still()
	for i in int(time * 60.0):
		await _tick()

func _go(step: Array) -> bool:
	var goal: Vector3 = step[1]
	var limit: float = step[2] if step.size() > 2 else 10.0
	var dive := step.size() > 3
	var swim: CisternSwim = level.find_children("*", "CisternSwim", true, false)[0]
	var time := 0.0
	var stuck := 0.0
	var best := INF
	var path := PackedVector3Array()
	while time < limit:
		var aim := goal
		if step[0] == "nav":
			if fmod(time, 0.4) < 0.017:
				path = NavigationServer3D.map_get_path(player.get_world_3d().navigation_map, player.global_position, goal, true, 5)
			while path.size() > 1 and (path[0] - player.global_position).length() < 0.9:
				path.remove_at(0)
			if path:
				aim = path[0]
		var to := aim - player.global_position
		var flat := Vector2(to.x, to.z).length()
		var left := player.global_position.distance_to(goal)
		if flat < 0.7 and (absf(goal.y - player.global_position.y) < 1.2 or not dive) and (step[0] == "go" or left < 1.6):
			break
		if flat > 0.1:
			player.view.set_facing(atan2(-to.x, -to.z), -0.1)
		_press(&"move_forward", flat > 0.35)
		_press(&"crouch", dive and swim.afloat and to.y < -0.3)
		_press(&"jump", swim.under and to.y > 0.3 or step[0] == "board" and swim.afloat)
		if left < best - 0.05:
			best = left
			stuck = 0.0
		stuck += 1.0 / 60.0
		if stuck > 0.35 and fmod(stuck, 0.5) < 0.1 and not swim.under:
			_press(&"jump", true)
		await _tick()
		time += 1.0 / 60.0
	_still()
	var gap := player.global_position.distance_to(goal)
	print("WALK   %s %s: at %s in %.1f s, %.1f m off%s, breath %.0f, hp %d, tide %.1f" % [step[0], goal, _at(), time, gap, " afloat" if swim.afloat else "", swim.breath, player.health, WorldFx.tide])
	await _picture(step[0])
	return Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length() < 1.6 and absf(goal.y - player.global_position.y) < 2.6

## Without a jump at the rim one swims under a raft instead of on to it, and up in the hollow below the ledge. Whoever ends up
## there swims clear and tries again; pushing on leads nowhere at any tide.
func _ride(id: String, beside: Vector3) -> bool:
	var raft: CisternRaft = level.get_node("Play/" + id)
	for tries in 6:
		await _go(["board", raft.global_position, 6.0])
		await _wait(0.5)
		if player.motor.on_ground and (player.global_position - raft.global_position).length() < raft.radius:
			var time := 0.0
			while WorldFx.tide < 1.0 and time < 40.0:
				await _tick()
				time += 1.0 / 60.0
			print("WALK   on %s at try %d, %.0f s for the tide, now %s" % [id, tries + 1, time, _at()])
			return true
		await _go(["go", beside, 6.0])
	return false

func _hook(id: String, land: Vector3) -> bool:
	var point: Node3D = level.get_node("Play/" + id)
	var to := point.global_position - player.view.aim_origin()
	player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await _wait(0.15)
	var seen := player.arsenal.grapple.candidate()
	await _picture(id)
	_press(&"grapple", true)
	await _tick()
	_press(&"grapple", false)
	var time := 0.0
	var flown := false
	var high := 0.0
	while time < 5.0:
		await _tick()
		time += 1.0 / 60.0
		high = maxf(high, player.global_position.y)
		var hauled := player.motor.mode == PlayerMotor.Mode.HOOK
		flown = flown or hauled
		if not flown or hauled:
			continue
		# Steers for the middle of the landing, braking as anyone would
		var off := (land - player.global_position) * Vector3(1, 0, 1)
		var want := off - player.velocity * Vector3(1, 0, 1) * 0.35
		player.view.set_facing(atan2(-off.x, -off.z), -0.5)
		var ahead := want.dot(player.view.forward())
		_press(&"move_forward", ahead > 0.3)
		_press(&"move_back", ahead < -0.3)
		_press(&"jump", ahead > 0.3 and land.y > player.global_position.y + 0.3)
		if player.motor.mode == PlayerMotor.Mode.WALK and player.is_on_floor() and off.length() < 1.2:
			break
	_still()
	var ok := absf(player.global_position.y - land.y) < 1.2
	print("WALK   hook %s, %.1f m, catches %s, highest %.1f, now at %s wanted %s%s" % [id, to.length(), seen.name if seen else &"nothing", high, _at(), land, "" if ok else "  MISSED"])
	await _picture(id)
	return true

func _use(id: String) -> bool:
	var node := level.get_node_or_null("Play/" + id)
	if not node:
		print("WALK   no %s" % id)
		return false
	print("WALK   use %s from %.1f m" % [id, node.global_position.distance_to(player.global_position)])
	if node is Interactable:
		(node as Interactable).use(player)
	else:
		player.global_position = node.global_position
	await _wait(0.5)
	return true

func _picture(tag: String) -> void:
	if not opt.has("shots"):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s_%02d_%s.jpg" % [opt.shots, _shot, tag], 0.85)
	_shot += 1
