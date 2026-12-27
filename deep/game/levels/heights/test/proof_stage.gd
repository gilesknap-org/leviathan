extends Node

func play(what: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://proof_heights.json"
	SaveFile.erase()
	seed(4)
	Game.level_id = &"heights"
	Game.set_flag(&"heights_seen_sea")
	get_tree().change_scene_to_file("res://levels/heights/heights.tscn")
	for i in 30:
		await get_tree().physics_frame
	var level: Level = Game.level
	level.player.invulnerable = true
	for w in what:
		await call("_" + w, level)

## Every hole must be playable: search aims and powers from the tee, then from wherever the best putt stopped.
func _golf(level: Level) -> void:
	var g: HeightsGolf = level.get_node("Play/Course")
	g.set_physics_process(false)
	for i in g.holes.size():
		var h: Dictionary = g.holes[i]
		var from := Vector2(h.tee[0], h.tee[1])
		var cup := Vector2(h.cup[0], h.cup[1])
		var used := 0
		var lost := 0
		var straight := ""
		while used < 8:
			used += 1
			var best := from
			var near := INF
			var got := false
			for k in 420:
				var a := atan2(-(cup - from).x, -(cup - from).y) + randf_range(-PI, PI) * (0.25 if k % 2 else 1.0)
				var end := _roll(g, i, from, a, randf())
				if end[0] == "lost":
					lost += 1
				if end[0] == "cup":
					got = true
					break
				if end[0] == "" and (end[1] as Vector2).distance_to(cup) < near:
					near = (end[1] as Vector2).distance_to(cup)
					best = end[1]
			if got:
				straight = "in"
				break
			from = best
		print("PROOF hole %d: %s in %d putts (par %d), %d balls lost" % [i + 1, straight if straight else "NOT holed", used, h.par, lost])
	g.set_physics_process(true)

func _roll(g: HeightsGolf, i: int, from: Vector2, a: float, p: float) -> Array:
	g.hole = i
	g.pos = from
	g.vel = Vector2(-sin(a), -cos(a)) * (0.5 + pow(p, 1.25) * HeightsGolf.FULL)
	var still := 0.0
	for n in 60 * 6 * 25:
		g.clock += 1.0 / 360.0
		match g.step(1.0 / 360.0):
			"cup":
				return ["cup", g.pos]
			"wet":
				return ["wet", from]
			"shaft":
				g.pos = Vector2(g._out[3], g._out[4])
				g.vel = Vector2(g._out[5], g._out[6])
		still = still + 1.0 / 360.0 if g.vel.length() < 0.05 else 0.0
		if still > 0.25:
			break
		if g.pos.distance_to(from) > 40.0:
			return ["lost", from]
	return ["", g.pos]

## One whole turn standing in a car, then out again at the bottom.
func _wheel(level: Level) -> void:
	var w: HeightsWheel = level.get_node("Play/Wheel")
	var p := level.player
	w._run_free()
	for i in 60:
		await get_tree().physics_frame
	var car: AnimatableBody3D
	while not car:
		await get_tree().physics_frame
		for c in w._cars:
			if c.position.y < -HeightsWheel.RADIUS + 0.35 and c.position.z < 0.0:
				car = c
	p.global_position = car.global_position + Vector3(0, -HeightsWheel.HANG + 0.1, 0)
	var top := -INF
	var slip := 0.0
	var ticks := 0
	while ticks < 60 * 90:
		await get_tree().physics_frame
		ticks += 1
		top = maxf(top, p.global_position.y)
		var local := car.to_local(p.global_position)
		slip = maxf(slip, Vector2(local.x, local.z).length())
		if absf(local.y + HeightsWheel.HANG) > 0.8 or slip > 1.6:
			print("PROOF wheel: FELL at %.0f s, %s, car %s" % [ticks / 60.0, p.global_position.snapped(Vector3.ONE * 0.1), local.snapped(Vector3.ONE * 0.01)])
			return
		if ticks > 60 * 60 and car.position.y < -HeightsWheel.RADIUS + 0.1:
			break
	print("PROOF wheel: rode round in %.0f s, top %.1f m, most drift %.2f m, feet now %.2f m above the ground" % [ticks / 60.0, top, slip, p.global_position.y])

## Where can a player get to, and can they get back? Floods outward from the walking mesh over real floors, half a metre
## at a time, climbing no more than a mantle, and lists every place from which there is no way back.
const STEP := 0.6
const CLIMB := 2.0

func _traps(level: Level) -> void:
	var map := level.get_world_3d().navigation_map
	while NavigationServer3D.map_get_closest_point(map, Vector3(20, 0, 0)).distance_to(Vector3(20, 0, 0)) > 1.0:
		await get_tree().physics_frame
	var space := level.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.5
	var fits := PhysicsShapeQueryParameters3D.new()
	fits.shape = body
	fits.collision_mask = Layers.WORLD
	var spots: Array[Vector3] = []
	var columns := {}
	var reached := {}
	var edge: Array[int] = []
	for ix in range(-110, 122):
		for iz in range(-75, 80):
			var from := Vector3(ix * STEP, 26, iz * STEP)
			var here: Array[int] = []
			while from.y > -3.5:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(from.x, -4, from.z), Layers.WORLD))
				if not hit:
					break
				from.y = hit.position.y - 0.25
				if hit.normal.y < 0.7:
					continue
				fits.transform = Transform3D(Basis(), hit.position + Vector3.UP * 1.12)
				if space.intersect_shape(fits, 1):
					continue
				here.append(spots.size())
				spots.append(hit.position)
			columns[Vector2i(ix, iz)] = here
	var home := {}
	for i in spots.size():
		if NavigationServer3D.map_get_closest_point(map, spots[i]).distance_to(spots[i]) < 0.6:
			home[i] = true
			reached[i] = true
			edge.append(i)
	var back := {}
	while edge:
		var i: int = edge.pop_back()
		for j in _next(spots, columns, i):
			if _passes(space, spots[i], spots[j]):
				if not back.has(j):
					back[j] = []
				back[j].append(i)
				if not reached.has(j):
					reached[j] = true
					edge.append(j)
	# Backwards from the mesh along the same steps
	var safe := home.duplicate()
	edge.assign(home.keys())
	while edge:
		var j: int = edge.pop_back()
		for i: int in back.get(j, []):
			if not safe.has(i):
				safe[i] = true
				edge.append(i)
	var bad := {}
	for i: int in reached:
		if not safe.has(i):
			var p := spots[i]
			var cell := Vector3i(roundi(p.x / 4.0) * 4, roundi(p.y), roundi(p.z / 4.0) * 4)
			bad[cell] = bad.get(cell, 0) + 1
			if bad[cell] < 6:
				print("PROOF   no way back from %s" % p.snapped(Vector3.ONE * 0.1))
	print("PROOF traps: %d floors, %d on the mesh, %d can be stood on, no way back from %s" % [spots.size(), home.size(), reached.size(), bad])

func _next(spots: Array[Vector3], columns: Dictionary, i: int) -> Array[int]:
	var out: Array[int] = []
	var c := Vector2i(roundi(spots[i].x / STEP), roundi(spots[i].z / STEP))
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for j: int in columns.get(c + d, []):
			if spots[j].y - spots[i].y < CLIMB:
				out.append(j)
	return out

func _passes(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var top := maxf(a.y, b.y)
	for h: float in [0.5, 1.2]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x, top + h, a.z), Vector3(b.x, top + h, b.z), Layers.WORLD)):
			return false
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x, a.y + 0.3, a.z), Vector3(a.x, top + h, a.z), Layers.WORLD)):
			return false
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(b.x, top + 1.2, b.z), b + Vector3.UP * 0.1, Layers.WORLD))

## Which way enemies are sent to somebody at the shooting gallery, from each entrance and from where they have been lost.
func _ways(level: Level) -> void:
	var map := level.get_world_3d().navigation_map
	while NavigationServer3D.map_get_closest_point(map, Vector3(20, 0, 0)).distance_to(Vector3(20, 0, 0)) > 1.0:
		await get_tree().physics_frame
	var zone := level.get_node("Play/FightArcade")
	var from: Array = zone.get_children().filter(func(n: Node) -> bool: return n is SpawnPoint).map(func(n: Node3D) -> Vector3: return n.global_position)
	for to: Vector3 in [Vector3(32, 0.6, 27.2), Vector3(32, 1.8, 27.2), Vector3(18, 0.6, 30)]:
		print("PROOF ways to %s, nearest mesh %s" % [to, NavigationServer3D.map_get_closest_point(map, to).snapped(Vector3.ONE * 0.1)])
		for a: Vector3 in from + [Vector3(29.2, -0.7, 17.9), Vector3(23.6, 0, 5.6)]:
			var path := NavigationServer3D.map_get_path(map, a, to, true, 1)
			var long := 0.0
			for i in range(1, path.size()):
				long += path[i].distance_to(path[i - 1])
			print("PROOF   from %s: %.0f m, %s" % [a.snapped(Vector3.ONE * 0.1), long, Array(path).map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1))])

## The floor across the railway room's threshold, from 0.8 m inside to 3 m outside, every 5 cm, in seven lines across the door.
func _sill(level: Level) -> void:
	var room := level.get_node("Play/Puzzle_railway") as Node3D
	var space := room.get_world_3d().direct_space_state
	var low := 0.0
	for x: float in [-0.95, -0.6, -0.3, 0.0, 0.3, 0.6, 0.95]:
		var row := []
		var was := INF
		for i in 77:
			var z := -0.8 + i * 0.05
			var from := room.to_global(Vector3(x, 1.0, z))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, Layers.WORLD))
			var y: float = (hit.position.y - room.global_position.y) if hit else -9.0
			low = minf(low, y)
			if absf(y - was) > 0.005:
				row.append("%.2f: %.3f" % [z, y])
			was = y
		print("PROOF sill x %.2f (metres outside the door: height) %s" % [x, ", ".join(row)])
	print("PROOF sill lowest %.3f" % low)

## Places the walking bot stuck, or never went, done as a person would: aim at the next point and hold keys. Nothing else moves the player.
## [name, start, [[point, keys]...]]; keys: f forward, s sprint, j jump tapped every 0.7 s, h jump held, c crouch, w let go for 0.8 s.
const HELD := [
	["tower ramp from its foot", Vector3(-18.5, -1.0, 28.6), [[Vector3(-15.6, 0, 28.6), "f"], [Vector3(-12.6, 1.4, 28.9), "f"]]],
	["tower from where the bot stuck, forward only", Vector3(-14.55, -0.5, 29.95), [[Vector3(-12.6, 1.4, 28.9), "f"]]],
	["tower from where the bot stuck, jumping", Vector3(-14.55, -0.5, 29.95), [[Vector3(-12.6, 1.4, 28.9), "fj"]]],
	["tower from where the bot stuck, round to the foot", Vector3(-14.55, -0.5, 29.95), [[Vector3(-17.5, 0, 30.4), "f"], [Vector3(-17.5, 0, 28.6), "f"], [Vector3(-12.6, 1.4, 28.9), "f"]]],
	["jetty from the lake, forward only", Vector3(-15.4, -1.0, 16.0), [[Vector3(-12, -0.2, 16), "f"]]],
	["jetty from the lake, jumping", Vector3(-15.4, -1.0, 16.0), [[Vector3(-12, -0.2, 16), "fj"]]],
	["lake to the beach, forward only", Vector3(-6, -1.0, 22), [[Vector3(-7, 0, 9.5), "f"], [Vector3(-7, 0, 3), "f"]]],
	["tower ramp from its foot, jumping", Vector3(-18.5, -1.0, 28.6), [[Vector3(-15.6, 0, 28.6), "fj"], [Vector3(-12.6, 1.4, 28.9), "f"]]],
	["tunnel island from the lake bed, forward only", Vector3(-24.5, -1.5, 36.0), [[Vector3(-28.5, 0.2, 36.0), "f"]]],
	["tunnel island from the lake bed, jumping", Vector3(-24.5, -1.5, 36.0), [[Vector3(-28.5, 0.2, 36.0), "fj"], [Vector3(-32.6, 0.2, 36.2), "f"]]],
	["tunnel island from the channel, north side, jumping", Vector3(-34, -1.5, 30.2), [[Vector3(-34, 0.2, 33.6), "fj"]]],
	["tunnel island from the channel, south side, jumping", Vector3(-34, -1.5, 39.4), [[Vector3(-34, 0.2, 36.4), "fj"]]],
	["off the tunnel island and out by the lake", Vector3(-30, 0.3, 36), [[Vector3(-24.5, -1.5, 36.0), "f"], [Vector3(-20, -1.2, 25), "f"], [Vector3(-7, 0, 12), "f"], [Vector3(-7, 0, 3), "f"]]],
]

const HELD2 := [
	["from under the pier out by the sand", Vector3(10, -1.5, 38.6), [[Vector3(16, -1.5, 34), "f"], [Vector3(24.4, -1.2, 22), "f"], [Vector3(24.4, 0, 10), "f"], [Vector3(24.4, 0, 5.0), "f"]]],
	["ladder inside the helter-skelter", Vector3(50.6, 0.1, 14.0), [[Vector3(47.3, 7.25, 14.0), "fl", 8.0], [Vector3(50.6, 7.25, 14.6), "f"]]],
	["into the helter-skelter from the prom", Vector3(50.0, 0.1, 5.0), [[Vector3(50.0, 0.1, 12.6), "f"], [Vector3(50.6, 0.1, 14.0), "f"]]],
	["back to land from the jetty's end", Vector3(-12, -0.2, 16.6), [[Vector3(-12, 0, 8), "f"]]],
	["jetty from outside its rail, forward only", Vector3(-14.35, -0.7, 13.65), [[Vector3(-12, 0, 11), "f", 5.0]]],
	["from the rail post where the bot stuck, forward only", Vector3(-14.29, 0.1, 13.29), [[Vector3(-12.6, 0, 10), "f", 5.0]]],
	["from the rail post where the bot stuck, jumping", Vector3(-14.29, 0.1, 13.29), [[Vector3(-12.6, 0, 10), "fj", 5.0]]],
	["lake to the promenade by the beach", Vector3(-6, -1.0, 22), [[Vector3(-6, 0, 9.5), "f"], [Vector3(-6, 0, 3), "f"]]],
	["tunnel: staff door out", Vector3(-43.8, -0.2, 26.4), [[Vector3(-43.8, 0, 23.4), "f"], [Vector3(-50, 0, 20.5), "f"], [Vector3(-50, 0, 11), "f"]]],
	["tunnel: staff door in", Vector3(-50, 0, 12), [[Vector3(-50, 0, 23.4), "f"], [Vector3(-43.8, 0, 23.4), "f"], [Vector3(-43.8, -0.2, 26.2), "f"]]],
	["tunnel: from where the bot stuck at the staff door, forward only", Vector3(-44.43, -0.2, 25.68), [[Vector3(-43.8, 0, 23.4), "f"]]],
	["tunnel: round the staff ledge", Vector3(-46.6, -0.2, 26.3), [[Vector3(-48.6, -0.2, 26.6), "f"], [Vector3(-48.6, -0.2, 42.6), "f"], [Vector3(-45.6, -0.2, 42.8), "f"]]],
	["tunnel: slipway to the island", Vector3(-22.8, -1.5, 34.9), [[Vector3(-27.6, 0.2, 34.9), "f"]]],
	["tunnel: slipway to the island, far side", Vector3(-44.6, -1.5, 34.9), [[Vector3(-40.4, 0.2, 34.9), "f"]]],
	["tunnel: slipway to the ledge", Vector3(-30, -1.5, 29.6), [[Vector3(-30, -0.2, 26.4), "f"]]],
	["tunnel: in by the east gate from the beach", Vector3(-6, 0, 11), [[Vector3(-18, -1.4, 29.4), "f"], [Vector3(-23, -1.5, 30.2), "f"], [Vector3(-26.2, -1.5, 31.4), "f"], [Vector3(-26.2, -1.5, 33.0), "f"]]],
	["steps up to the pier", Vector3(18, 0, 3), [[Vector3(18, 0.6, 9), "f"]]],
	["steps up to the golf", Vector3(21, 0, -5), [[Vector3(21, 0.6, -10.6), "f"]]],
	["staff stairs up to Sky Control", Vector3(45.4, 0, -36.5), [[Vector3(42, 0.2, -36.5), "f"], [Vector3(38.6, 0.25, -38.4), "f"], [Vector3(36.4, 1.0, -40.2), "f"], [Vector3(19, 9.2, -40.3), "f"], [Vector3(2, 9.2, -40.2), "f"]]],
	["down from Sky Control", Vector3(2, 9.2, -40.2), [[Vector3(19, 9.2, -40.3), "f"], [Vector3(36.4, 1.0, -40.2), "f"], [Vector3(38.6, 0.25, -38.4), "f"], [Vector3(44, 0.0, -36.5), "f"]]],
	["cable station: up the platform to its closed edge", Vector3(6, 0, -4.5), [[Vector3(6, 3.4, -27.6), "f", 20.0], [Vector3(6, 3.4, -28.2), "f"]]],
]

## What stands on a patch of floor, seen from above: # solid at that height, . clear; one letter to 0.25 m.
func _plan(level: Level, lo: Vector3, hi: Vector3) -> void:
	var z := lo.z
	while z <= hi.z:
		var row := ""
		var x := lo.x
		while x <= hi.x:
			var box := PhysicsShapeQueryParameters3D.new()
			box.shape = BoxShape3D.new()
			(box.shape as BoxShape3D).size = Vector3(0.2, 0.5, 0.2)
			box.transform.origin = Vector3(x, lo.y, z)
			box.collision_mask = 1
			row += "#" if level.get_world_3d().direct_space_state.intersect_shape(box, 1) else "."
			x += 0.25
		print("PROOF plan z %6.2f from x %.1f: %s" % [z, lo.x, row])
		z += 0.25

const HELD3 := [
	["in through the turnstile, no cutscene", Vector3(63, 0.1, 0), [[Vector3(55, 0, 0), "f", 5.0]]],
	["in the lake, from the odd stop", Vector3(-20.47, -1.58, 25.6), [[Vector3(-21, -1.5, 29.4), "f"]]],
	["after the parade, from where the bot stuck, straight on", Vector3(14.49, 0, -5.11), [[Vector3(9, 0, -5.2), "f", 4.0]]],
	["after the parade, from where the bot stuck, round the crate", Vector3(14.49, 0, -5.11), [[Vector3(14.4, 0, -3.2), "f"], [Vector3(8, 0, -4), "f"], [Vector3(6, 3.4, -16), "f"], [Vector3(4, 3.4, -24), "f"]]],
	["after the parade, from where the bot stuck, jumping", Vector3(14.49, 0, -5.11), [[Vector3(9, 0, -5.2), "fj", 4.0]]],
	["along the promenade there, at z -3.6", Vector3(17, 0, -3.6), [[Vector3(8, 0, -3.6), "f", 4.0]]],
	["along the promenade there, at z -2", Vector3(17, 0, -2), [[Vector3(8, 0, -2), "f", 4.0]]],
	["ladder inside the helter-skelter, and on to the top deck", Vector3(50.6, 0.1, 14.0), [[Vector3(47.3, 7.25, 14.0), "fl", 8.0], [Vector3(47.9, 7.25, 14.0), "w"], [Vector3(48.4, 7.25, 13.1), "f", 4.0], [Vector3(49.3, 7.25, 12.8), "f", 4.0], [Vector3(50.8, 7.25, 14.3), "f", 4.0]]],
	["tunnel, north channel to the east gate", Vector3(-42.7, -1.54, 31.0), [[Vector3(-33, -1.5, 29.4), "f"], [Vector3(-27, -1.5, 29.4), "f"], [Vector3(-21, -1.5, 29.4), "fp"]]],
	["tunnel, along the staff ledge past the props, wall side", Vector3(-33, -0.1, 26.0), [[Vector3(-36.5, -0.2, 25.8), "f"], [Vector3(-42, -0.2, 25.8), "fp"]]],
	["tunnel, along the staff ledge past the props, jumping", Vector3(-33, -0.1, 26.0), [[Vector3(-42, -0.2, 26.2), "fj"]]],
	["tunnel, along the staff ledge the other way", Vector3(-43.8, -0.1, 26.2), [[Vector3(-31, -0.2, 26.2), "f"]]],
	["tunnel, from the channel to the ledge and its flare", Vector3(-32.84, -1.5, 29.44), [[Vector3(-30, -1.4, 29.2), "f"], [Vector3(-30, -0.2, 26.0), "f"], [Vector3(-48.6, -0.2, 26.0), "fp"], [Vector3(-48.6, -0.2, 42.6), "f"], [Vector3(-45.6, -0.2, 42.8), "f"]]],
	["from under the pier out by the sand, west side", Vector3(10, -1.5, 36), [[Vector3(4, -1.5, 33), "f"], [Vector3(1, -1.2, 24), "f"], [Vector3(-6, 0, 9.5), "f"], [Vector3(-6, 0, 3), "f"]]],
	["off the big wheel's deck", Vector3(-39.2, 0.8, 1.6), [[Vector3(-34, 0, 3), "f"]]],
	["on to the big wheel's deck", Vector3(-34, 0, 3), [[Vector3(-39.4, 0.6, 0.6), "f"]]],
]

func _held3(level: Level) -> void:
	Game.set_flag(&"heights_seen_sea")
	_plan(level, Vector3(10, 0.5, -7), Vector3(18, 0.5, -2))
	_plan(level, Vector3(-49, 0.4, 25), Vector3(-29, 0.4, 27.5))
	await _runs(level, HELD3)

func _held2(level: Level) -> void:
	await _runs(level, HELD2)
	Game.set_flag(&"heights_parade_done")
	var parade := level.get_node("Play/Parade") as HeightsParade
	parade.over = true
	parade._leave_float()
	await _runs(level, [["into the float shed once the parade has left it", Vector3(-31.5, 0, -4), [[Vector3(-31.5, 0, -9.5), "f"], [Vector3(-33.8, 0, -12.4), "f"], [Vector3(-28.8, 0, -12.6), "f"]]]])
	var p := level.player
	p.global_position = Vector3(50.8, 7.35, 14.5)
	for i in 40:
		await get_tree().physics_frame
	var slide := level.get_node("Play/Slide") as Interactable
	var t := 0.0
	var used := [false]
	slide.used.connect(func(_p: Player) -> void: used[0] = true)
	while t < 4.0 and not used[0]:
		var to := slide.global_position - p.view.aim_origin()
		p.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		if p.interact.target == slide:
			Input.action_press(&"interact")
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release(&"interact")
	for i in 900:
		await get_tree().physics_frame
	print("PROOF held helter-skelter slide: use key %s, player ends at %s, in control %s" % ["worked" if used[0] else "NEVER OFFERED", p.global_position.snapped(Vector3.ONE * 0.1), p.controlled])

## Rides: get on on foot, stand still, and see where one is taken.
func _rides(level: Level) -> void:
	for i in 40:
		await get_tree().physics_frame
	var p := level.player
	var swans := level.get_node("Play/Swans") as HeightsSwans
	p.global_position = Vector3(-11.4, 0, 16.2)
	await _board(p, "swan", swans._boats, func(b: Node3D) -> bool: return b.global_position.distance_to(Vector3(-12, -0.57, 18.4)) < 0.9, Vector3(0, 0, 0.1), 75.0)
	var w := level.get_node("Play/Wheel") as HeightsWheel
	w._run_free()
	p.global_position = Vector3(-39.2, 0.8, 1.6)
	print("PROOF ride wheel waits at %s" % p.global_position)
	await _board(p, "wheel", w._cars, func(c: Node3D) -> bool: return c.position.y < -HeightsWheel.RADIUS + 0.12 and absf(c.position.z) < 0.9, Vector3(0, -HeightsWheel.HANG, 0), 90.0)

func _board(p: Player, name_: String, cars: Array, near: Callable, seat: Vector3, seconds: float) -> void:
	var car: Node3D
	var t := 0.0
	while not car and t < 40.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		for c: Node3D in cars:
			if near.call(c):
				car = c
	if not car:
		print("PROOF ride %s: none came" % name_)
		return
	var on := false
	var tries := 0.0
	while tries < 6.0 and not on:
		var to := car.to_global(seat) - p.global_position
		p.view.set_facing(atan2(-to.x, -to.z), 0.0)
		Input.action_press(&"move_forward")
		if fmod(tries, 1.0) < 0.1 and tries > 2.0:
			Input.action_press(&"jump")
		else:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		tries += 1.0 / 60.0
		on = Vector2(to.x, to.z).length() < 0.35 and absf(to.y) < 0.4
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	print("PROOF ride %s: %s after %.1f s of walking%s, at %s" % [name_, "aboard" if on else "COULD NOT BOARD", tries, " and jumping" if tries > 2.0 else "", p.global_position.snapped(Vector3.ONE * 0.1)])
	var far := 0.0
	var top := -INF
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
		far = maxf(far, Vector2(car.to_local(p.global_position).x, car.to_local(p.global_position).z).length())
		top = maxf(top, p.global_position.y)
		if i % 900 == 899:
			print("PROOF ride %s: %3d s, player %s, %.2f m from the middle of the car" % [name_, (i + 1) / 60, p.global_position.snapped(Vector3.ONE * 0.1), Vector2(car.to_local(p.global_position).x, car.to_local(p.global_position).z).length()])
	print("PROOF ride %s: strayed at most %.2f m, top %.1f m" % [name_, far, top])

func _held(level: Level) -> void:
	await _runs(level, HELD)

func _runs(level: Level, runs: Array) -> void:
	for i in 40:
		await get_tree().physics_frame
	for run: Array in runs:
		var p := level.player
		p.global_position = run[1]
		p.velocity = Vector3.ZERO
		for i in 40:
			await get_tree().physics_frame
		var from := p.global_position
		var ok := true
		var time := 0.0
		var top := -INF
		for leg: Array in run[2]:
			var t := 0.0
			while Vector2(p.global_position.x - leg[0].x, p.global_position.z - leg[0].z).length() > 0.6 or absf(p.global_position.y - leg[0].y) > 1.2:
				var to: Vector3 = leg[0] - p.global_position
				p.view.set_facing(atan2(-to.x, -to.z), 0.0)
				if "w" in leg[1]:
					# Let go of everything and wait
					await get_tree().create_timer(0.8).timeout
					break
				Input.action_press(&"move_forward")
				if "l" in leg[1]:
					var ladder := OnLadders.beside(p, p.global_position)
					if ladder and not OnLadders.press(p, ladder):
						var on := ladder.line(1.0) - p.global_position
						p.view.set_facing(atan2(-on.x, -on.z), 0.0)
				if "s" in leg[1]:
					Input.action_press(&"sprint")
				if "c" in leg[1]:
					Input.action_press(&"crouch")
				if "h" in leg[1] or "j" in leg[1] and fmod(t, 0.7) < 0.1:
					Input.action_press(&"jump")
				else:
					Input.action_release(&"jump")
				await get_tree().physics_frame
				t += 1.0 / 60.0
				top = maxf(top, p.global_position.y)
				if "p" in leg[1] and fmod(t, 0.5) < 0.017:
					print("PROOF   %.1f s %s floor %s" % [t, p.global_position.snapped(Vector3.ONE * 0.01), p.is_on_floor()])
				if t > (leg[2] if leg.size() > 2 else 12.0):
					ok = false
					break
			for a: StringName in [&"move_forward", &"sprint", &"crouch", &"jump", &"interact"]:
				Input.action_release(a)
			time += t
			if not ok:
				print("PROOF held %s: STOPPED on the way to %s at %s, highest %.2f (keys %s)" % [run[0], leg[0], p.global_position.snapped(Vector3.ONE * 0.01), top, leg[1]])
				for i in p.get_slide_collision_count():
					var hit := p.get_slide_collision(i)
					print("PROOF   held up by %s (%s) at %s, normal %s" % [hit.get_collider(), (hit.get_collider() as Node).get_path(), hit.get_position().snapped(Vector3.ONE * 0.01), hit.get_normal().snapped(Vector3.ONE * 0.01)])
				break
		if ok:
			print("PROOF held %s: PASSED in %.1f s, from %s to %s" % [run[0], time, from.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1)])

# ---- can anybody be trapped in the lake? ---------------------------------

## Where a strict walk stuck once, and round it: the swans' track, the bank by the jetty and the tower, the tunnel's mouth.
const LAKE := [Vector3(-18.2, -1.55, 24.0), Vector3(-20.4, -1.55, 25.6), Vector3(-17.0, -1.55, 19.6), Vector3(-15.0, -1.1, 15.2),
	Vector3(-19.0, -1.1, 14.2), Vector3(-26.0, -1.4, 15.0), Vector3(-15.6, -1.2, 26.0), Vector3(-23.2, -1.55, 28.0), Vector3(-22.6, -1.55, 22.0)]

func _escape0(level: Level) -> void:
	await _escape(level, LAKE.slice(0, 3))

func _escape1(level: Level) -> void:
	await _escape(level, LAKE.slice(3, 6))

func _escape2(level: Level) -> void:
	await _escape(level, LAKE.slice(6))

func _hold(key: Key, on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = on
	Input.parse_input_event(event)

## Out: standing on the promenade, the beach's top or the jetty.
func _on_land(p: Player) -> bool:
	return p.is_on_floor() and p.global_position.y > -0.35 and p.global_position.z < 18.0

## Real keys held down, forward and a jump every 0.8 s. `to` is a heading, or with `aim` a spot to keep facing. Returns [seconds to dry land or INF, furthest from the start].
func _try(p: Player, from: Vector3, to: Vector3, aim: bool, jump: bool, limit: float) -> Array:
	p.global_position = from
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	for i in 20:
		await get_tree().physics_frame
	var start := p.global_position
	var far := 0.0
	var out := INF
	_hold(KEY_W, true)
	for i in int(limit * 60.0):
		var dir := (to - p.global_position) if aim else to
		p.view.set_facing(atan2(-dir.x, -dir.z), 0.0)
		if jump and i % 48 == 0:
			_hold(KEY_SPACE, true)
		if jump and i % 48 == 20:
			_hold(KEY_SPACE, false)
		await get_tree().physics_frame
		far = maxf(far, start.distance_to(p.global_position))
		if _on_land(p):
			out = i / 60.0
			break
	_hold(KEY_W, false)
	_hold(KEY_SPACE, false)
	return [out, far]

func _escape(level: Level, spots: Array) -> void:
	var p := level.player
	for at: Vector3 in spots:
		var land := 0
		var loose := 0
		var worst := 0.0
		var row := []
		for d in 16:
			var got: Array = await _try(p, at, Vector3.FORWARD.rotated(Vector3.UP, d * TAU / 16.0), false, true, 12.0)
			land += int(got[0] < INF)
			loose += int(got[1] > 4.0)
			worst = maxf(worst, got[0] if got[0] < INF else 0.0)
			row.append("%s%.0f" % ["*" if got[0] < INF else "", got[0] if got[0] < INF else got[1]])
		print("PROOF escape %s, one heading for 12 s: %d of 16 on land (slowest %.1f s), %d of 16 more than 4 m away. Each: *seconds to land, or metres got: %s" % [at, land, worst, loose, " ".join(row)])
		for goal: Array in [["beach", Vector3(-6, 0, 8)], ["jetty", Vector3(-12, 0, 15.5)], ["bank straight ahead", Vector3(at.x, 0, 8)]]:
			for jump: bool in [true, false]:
				var got: Array = await _try(p, at, goal[1], true, jump, 30.0)
				print("PROOF escape %s facing the %s, %s: %s" % [at, goal[0], "forward and jump" if jump else "forward only", "on land in %.1f s" % got[0] if got[0] < INF else "NOT in 30 s, got %.1f m, at %s" % [got[1], p.global_position.snapped(Vector3.ONE * 0.1)]])

## The same with the Tunnel of Love's stalker roused and after the player; and what becomes of one who only stands there.
func _love(level: Level) -> void:
	var p := level.player
	var zone := level.get_node("Play/FightLove") as EncounterZone
	for at: Vector3 in [LAKE[0], LAKE[1], LAKE[7]]:
		var land := 0
		var fighting := 0
		var row := []
		for d in 16:
			await _rouse(p, zone)
			fighting += int(zone.running)
			var got: Array = await _try(p, at, Vector3.FORWARD.rotated(Vector3.UP, d * TAU / 16.0), false, true, 8.0)
			land += int(got[0] < INF)
			row.append("%s%.0f" % ["*" if got[0] < INF else "", got[0] if got[0] < INF else got[1]])
		print("PROOF love %s, stalker after them (%d of 16 with the fight on), one heading for 8 s: %d of 16 on land: %s" % [at, fighting, land, " ".join(row)])
		for goal: Array in [["beach", Vector3(-6, 0, 8)], ["jetty", Vector3(-12, 0, 15.5)], ["bank straight ahead", Vector3(at.x, 0, 8)]]:
			await _rouse(p, zone)
			var got: Array = await _try(p, at, goal[1], true, true, 30.0)
			print("PROOF love %s facing the %s: %s, fight on %s, %s" % [at, goal[0], "on land in %.1f s" % got[0] if got[0] < INF else "NOT in 30 s, at %s" % p.global_position, zone.running, _who()])

func _stand(level: Level) -> void:
	var p := level.player
	var zone := level.get_node("Play/FightLove") as EncounterZone
	await _rouse(p, zone)
	p.global_position = LAKE[0]
	for i in 60 * 150:
		await get_tree().physics_frame
		if i % 600 == 0:
			print("PROOF stand %3d s: player %s, fight on %s, in combat %s, %s" % [i / 60, p.global_position.snapped(Vector3.ONE * 0.1), zone.running, Game.in_combat(), _who()])

func _rouse(p: Player, zone: EncounterZone) -> void:
	p.global_position = Vector3(-26.5, -1.5, 33.0)
	p.velocity = Vector3.ZERO
	for i in 30:
		await get_tree().physics_frame
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if zone.is_ancestor_of(e) or e.id == &"stalker" and e.global_position.distance_to(p.global_position) < 30.0:
			zone._point_at_player(e, 0.0)
	await get_tree().physics_frame

func _who() -> String:
	var out := PackedStringArray()
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.global_position.distance_to(Game.level.player.global_position) < 45.0 and e.id == &"stalker":
			out.append("%s %s %.1f m off, hunting %s" % [e.id, e.global_position.snapped(Vector3.ONE * 0.1), e.global_position.distance_to(Game.level.player.global_position), e.is_hunting()])
	return ", ".join(out)

## The jamb of the tunnel's south gate, where a strict walk stuck once.
func _jamb(level: Level) -> void:
	_plan(level, Vector3(-27, -0.9, 36), Vector3(-21, -0.9, 43))
	await _escape(level, [Vector3(-23.41, -1.55, 38.32)])
	await _runs(level, [["in by the south gate from the jamb, straight at the next point", Vector3(-23.41, -1.55, 38.32), [[Vector3(-24.6, -1.4, 39.6), "fp"]]],
		["in by the south gate from the jamb, to the island", Vector3(-23.41, -1.55, 38.32), [[Vector3(-23.4, -1.5, 40.3), "f"], [Vector3(-26.2, -1.5, 40.2), "f"], [Vector3(-26.2, 0.2, 36.2), "fj"]]]])

## The arcade floor where a strict walk stuck once: how far one gets from it, each way.
func _arcade(level: Level) -> void:
	_plan(level, Vector3(11.5, 1.1, 29.5), Vector3(20, 1.1, 37))
	await _escape(level, [Vector3(14.7, 0.65, 32.56), Vector3(14.3, 0.8, 34.6), Vector3(12.6, 0.65, 31.0)])
	await _runs(level, [["arcade, from where the bot stuck to the token, forward only", Vector3(14.7, 0.65, 32.56), [[Vector3(14.3, 0.7, 34.7), "f"], [Vector3(15.6, 0.7, 36.5), "f"], [Vector3(17.2, 0.7, 38.5), "f"], [Vector3(20.0, 0.7, 39.4), "f"]]]])

# ---- the five that take the view or the controls, by one player ---------

func _mouse(on: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = on
	Input.parse_input_event(event)

func _key(on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.keycode = KEY_E
	event.pressed = on
	Input.parse_input_event(event)

func _until(what: Callable, longest: float) -> bool:
	for i in int(longest * 60.0):
		if what.call():
			return true
		await get_tree().physics_frame
	return what.call()

func _say(ok: bool, what: String) -> void:
	print("PROOF %s %s" % ["ok  " if ok else "FAIL", what])

func _five(level: Level) -> void:
	var p := level.player
	var mine := func() -> bool: return p.controlled and p.view.camera.current and p.view.hands.visible
	Game.loadout.give_weapon(&"spanner")
	var course: HeightsGolf = level.get_node("Play/Course")
	course._tees[0].use(p)
	_say(course.playing and course._camera.current and not p.controlled, "golf takes the view")
	while not course.done[0]:
		await _until(func() -> bool: return course._armed and not course.rolling, 5.0)
		_mouse(true)
		await _until(func() -> bool: return course.power > 0.4, 3.0)
		_mouse(false)
		await _until(func() -> bool: return course.rolling, 1.0)
		await _until(func() -> bool: return not course.rolling or course._sunk, 20.0)
	var stood := course.clock
	await _until(func() -> bool: return not course.playing, 3.0)
	_say(mine.call() and Game.flag(&"score_golf") == course.strokes[0] and not course._tees[0].enabled and course.clock - stood < 0.1, "and gives it back after %d, the card says %s" % [course.strokes[0], Game.flag(&"score_golf")])
	# Left with the button in a frame without a tick of the legs, with the tee in view: it must stay left
	var tee := course._tees[1]
	p.global_position = tee.global_position + Vector3(0, -0.1, 0.9)
	await _until(func() -> bool:
		var to := tee.use_point() - p.view.aim_origin()
		p.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		return p.interact.target == tee, 2.0)
	tee.use(p)
	await _until(func() -> bool: return course._armed, 2.0)
	_key(true)
	Input.flush_buffered_events()
	course.leave()
	var again := await _until(func() -> bool: return course.playing, 0.4)
	_key(false)
	_say(not again and mine.call() and p.interact.target == tee, "and the press that leaves a hole does not take it up again")
	var scope: HeightsToy = level.get_node("Play/Telescope")
	p.global_position = scope.use_point() + Vector3(1.0, -1.35, 0)
	scope.use(p)
	var wheel: HeightsWheel = level.get_node("Play/Wheel")
	_say(scope._camera.current and wheel._dobbs._wave > 11.0, "the telescope shows somebody waving")
	await _until(func() -> bool: return scope._armed, 2.0)
	_key(true)
	await _until(func() -> bool: return not scope._camera, 2.0)
	_key(false)
	_say(mine.call(), "and lets go")
	var photo: HeightsToy = level.get_node("Play/PhotoBoard")
	photo.use(p)
	_say(photo._flash.light_energy > 5.0 and p.controlled and not photo.can_use(p), "the photograph flashes")
	var slide: HeightsToy = level.get_node("Play/Slide")
	slide.use(p)
	_say(not p.controlled and await _until(func() -> bool: return slide._run < 0.0, 20.0) and mine.call() and p.global_position.y < 1.5, "the slide ends at %s" % p.global_position)
	var game: HeightsStrength = level.get_node("Play/Strength")
	p.global_position = Vector3(51.5, 0.1, -3.6)
	for least: float in [0.4, 0.985]:
		await _until(func() -> bool: return game.can_use(p), 6.0)
		game.use(p)
		await _until(func() -> bool: return game._armed and pow(0.5 - 0.5 * cos(game._sweep * 3.6), 0.8) > least, 6.0)
		_mouse(true)
		await _until(func() -> bool: return not game.playing, 1.0)
		_mouse(false)
		await _until(func() -> bool: return game._card._score.text.contains("   "), 5.0)
		var said := game._card._score.text
		_say(await _until(mine, 4.0) and Game.flag(&"score_strength") == game._best and bool(Game.flag(&"heights_bell")) == (least > 0.9), "the strength tester says '%s'" % said)

# ---- what a reading of the level found, by one player -------------------

## Where the button that points the way leads, as the player asks it.
func _bearing(p: Player) -> String:
	var best := ""
	var far := INF
	for m: ObjectiveMarker in get_tree().get_nodes_in_group(&"objective"):
		if m.active and m.global_position.distance_to(p.global_position) < far:
			far = m.global_position.distance_to(p.global_position)
			best = m.name
	return best

func _again(p: Player) -> Level:
	var old := Game.level
	p.invulnerable = false
	p.take_hit(Hit.make(9999.0, &"blast", null, p.global_position, Vector3.UP))
	await _until(func() -> bool: return not p.alive, 2.0)
	Game.retry()
	await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level != old and not Game.is_busy(), 20.0)
	for i in 30:
		await get_tree().physics_frame
	return Game.level

## Looks at it and presses the button, from where one stands to shoot.
func _take(p: Player, thing: Interactable, from: Vector3) -> bool:
	p.global_position = from
	p.velocity = Vector3.ZERO
	var seen := await _until(func() -> bool:
		var to := thing.use_point() - p.view.aim_origin()
		p.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		return p.interact.target == thing, 2.0)
	_key(true)
	for i in 6:
		await get_tree().physics_frame
	_key(false)
	for i in 6:
		await get_tree().physics_frame
	return seen

func _gallery(level: Level) -> void:
	var stand := Vector3(32, 0.65, 27.2)
	var p := level.player
	var kit := Loadout.new()
	kit.give_weapon(&"spanner")
	Game.loadout = kit
	Game.level_states.erase("heights")
	get_tree().change_scene_to_file("res://levels/heights/heights.tscn")
	await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level != level, 20.0)
	for i in 30:
		await get_tree().physics_frame
	level = Game.level
	p = level.player
	(level.get_node("Play/CheckPier") as Checkpoint).activate()
	var g: HeightsGallery = level.get_node("Play/GalleryGame")
	_say(not g.can_use(p) and await _take(p, level.get_node("Play/GalleryGun"), stand), "with the spanner only, the gun on the counter is offered")
	_say(Game.loadout.has_weapon(&"rivet_gun") and p.arsenal.loaded(&"rivet_gun") == 12 and Game.loadout.reserve.rivets == 24, "and is one's own, with %d and %d rivets" % [p.arsenal.loaded(&"rivet_gun"), Game.loadout.reserve.rivets])
	for turn in 2:
		p.invulnerable = true
		_say(await _take(p, g, stand) and g.playing, "round %d begins" % (turn + 1))
		# The ducks are shot by the walk
		for i in 60:
			await get_tree().physics_frame
		Coop.tell(g, &"shot", 9)
		Coop.tell(g, &"shot", 15)
		while g.points < HeightsGallery.TARGET:
			Coop.tell(g, &"shot", 0)
		g.time = 0.1
		await _until(func() -> bool: return not g.playing, 3.0)
		var open := false
		var fight: EncounterZone = level.get_node("Play/FightArcade")
		for i in 420:
			open = open or g.can_use(p)
			await get_tree().physics_frame
		_say(not open and fight.running and g.stopped, "won with %d: nobody shoots again, and the fight is on" % g.points)
		if turn == 0:
			level = await _again(p)
			p = level.player
			g = level.get_node("Play/GalleryGame")
			if not Game.loadout.has_weapon(&"rivet_gun"):
				_say(await _take(p, level.get_node("Play/GalleryGun"), stand), "after a death the gun lies there again")
			_say(not g.stopped and g.can_use(p), "and the gallery is open again")
	Game.set_flag(&"heights_arcade_done")
	(level.get_node("Play/FightArcade") as EncounterZone).done = true
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.is_hunting():
			e.queue_free()
	await _until(func() -> bool: return not Game.in_combat(), 5.0)
	_say(Game.save(), "saved after the fight, before the token is taken")
	level = await _again(p)
	g = level.get_node("Play/GalleryGame")
	_say(g.stopped and not g.can_use(level.player) and level.get_node_or_null("Play/GalleryGun") == null, "and after a reload it stays shut, and the gun is not there twice")

func _promenade(level: Level) -> void:
	var p := level.player
	var parade: HeightsParade = level.get_node("Play/Parade")
	var wheel: HeightsWheel = level.get_node("Play/Wheel")
	p.global_position = Vector3(-36, 0.1, 7.2)
	await get_tree().physics_frame
	wheel._lever.use(p)
	_say(Game.objective == "Stay by the lever", "by the lever: '%s'" % Game.objective)
	p.global_position = Vector3(28, 0.1, 0.6)
	await _until(func() -> bool: return not wheel.holding, 6.0)
	_say(Game.objective == HeightsLevel.goal() and wheel._lever.can_use(p), "away from it: '%s'" % Game.objective)
	for flag: StringName in [&"heights_seen", &"heights_arcade_done", &"heights_token_arcade", &"heights_token_lake", &"puzzle_railway"]:
		Game.set_flag(flag)
	await get_tree().physics_frame
	var token: Interactable = level.get_node("Play/RailwayToken")
	p.global_position = Vector3(26.7, 0.65, -22.0)
	_say(_bearing(p) == "BearingWindow", "two tokens: the way is to the third (%s)" % _bearing(p))
	await _until(func() -> bool: return token.can_use(p), 5.0)
	_say(await _take(p, token, Vector3(26.7, 0.65, -22.0)) and HeightsLevel.tokens() == 3, "the railway's token is the last")
	_say(_bearing(p) == "BearingParade" and not parade.begun(), "then the way is to the promenade (%s), '%s'" % [_bearing(p), Game.objective])
	p.global_position = Vector3(8, 0.1, -0.5)
	_say(await _until(parade.begun, 2.0), "where the parade begins")
	Game.set_flag(&"heights_parade_done")
	_say(_bearing(p) == "BearingOut", "after it back out by the turnstile (%s)" % _bearing(p))

# ---- the three tokens are pointed out (token_cue.gd), to one player ------

const TOKENS := {
	TokenArcade = [Vector3(14, 0.65, 39.6), &"heights_token_arcade", &"heights_arcade_done"],
	RailwayToken = [Vector3(25.0, 0.65, -19.0), &"heights_token_golf", &"puzzle_railway"],
	TokenLake = [Vector3(-37.5, 0.25, 35.0), &"heights_token_lake", &""],
}

func _move(by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = by
	event.relative = by
	Input.parse_input_event(event)

func _walk_key(on: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.keycode = KEY_W
	event.pressed = on
	Input.parse_input_event(event)

## Stand there with one's back to it.
func _back_to(p: Player, from: Vector3, thing: Node3D) -> void:
	p.velocity = Vector3.ZERO
	p.place(Transform3D(Basis(), from))
	p.view.set_facing(atan2(from.x - thing.global_position.x, from.z - thing.global_position.z) + PI, 0.0)
	p.view._glide_at = 1.0

func _off(p: Player, thing: Node3D) -> float:
	return rad_to_deg(p.view.forward().angle_to(thing.global_position - p.view.aim_origin()))

## Won just now, and in peace: does the view begin to turn within so many seconds?
func _turns(p: Player, token: HeightsToken, from: Vector3, seconds := 5.0) -> bool:
	_back_to(p, from, token)
	for i in 20:
		await get_tree().physics_frame
	token.cue.won()
	return await _until(func() -> bool: return token.cue._turning, seconds)

func _token(level: Level) -> void:
	var p := level.player
	Game.loadout.give_weapon(&"rivet_gun")
	for title: String in TOKENS:
		if OS.has_environment("ONLY") and OS.get_environment("ONLY") != title:
			continue
		var token: HeightsToken = level.get_node("Play/" + title)
		var from: Vector3 = TOKENS[title][0]
		_say(not token.known() and not token.cue.visible, title + ": nothing is said of it before")
		# The game's own way to it
		match title:
			"TokenArcade":
				var fight: EncounterZone = level.get_node("Play/FightArcade")
				_back_to(p, from, token)
				fight.start()
				await _until(func() -> bool:
					for e: Enemy in fight._alive.duplicate():
						if is_instance_valid(e) and e.alive and e.damaged.is_connected(token._on_hit):
							e.take_hit(Hit.make(9999.0, &"blast", p, e.global_position, Vector3.UP))
					_back_to(p, from, token)
					return fight.done, 90.0)
				_say(fight.done and token._hand == p, title + ": the fight is won")
				for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
					if e.alive and e.global_position.distance_to(from) < 25.0:
						print("PROOF   still about: %s %s, %.0f m" % [e.get_path(), e.id, e.global_position.distance_to(from)])
			"RailwayToken":
				_back_to(p, from, token)
				Game.set_flag(&"puzzle_railway")
			"TokenLake":
				var stalker: Enemy = level.get_node("Play/FightLove/Stalker0")
				stalker.process_mode = Node.PROCESS_MODE_DISABLED
				var was := stalker.global_position
				stalker.global_position = token.global_position + Vector3(8, 0, 0)
				_back_to(p, from, token)
				_say(await _until(func() -> bool: return token.cue.visible, 3.0) and not await _until(func() -> bool: return token.cue._turning, 4.0), title + ": with the stalker about it is marked, and nobody is turned")
				stalker.global_position = was
				stalker.take_hit(Hit.make(9999.0, &"blast", p, stalker.global_position, Vector3.UP))
				_back_to(p, from, token)
		var began := await _until(func() -> bool: return token.cue._turning, 14.0)
		var far := _off(p, token)
		await _until(func() -> bool: return not token.cue._turning, 4.0)
		_say(began and far > 90.0 and _off(p, token) < 3.0, "%s: the view turns to it, from %.0f to %.1f degrees off" % [title, far, _off(p, token)])
		_say(token.known() and token.cue.visible and token.cue._words.modulate.a > 0.5 and token.cue._seen, title + ": and the words and the mark are there")
		# What puts an end to it
		for way: String in ["mouse", "button", "step"]:
			began = await _turns(p, token, from)
			for i in 12:
				await get_tree().physics_frame
			var at := p.view.yaw
			match way:
				"mouse": _move(Vector2(3, 0))
				"button": _mouse(true)
				"step": _walk_key(true)
			var most := 0.0
			for i in 30:
				await get_tree().physics_frame
				await get_tree().process_frame
				most = maxf(most, absf(wrapf(p.view.yaw - at, -PI, PI)))
			_mouse(false)
			_walk_key(false)
			_say(began and not token.cue._turning and most < 0.03 and _off(p, token) > 40.0, "%s: a %s ends it at once, %.2f degrees more" % [title, way, rad_to_deg(most)])
		# What keeps it from beginning
		_back_to(p, from, token)
		var to := token.global_position - p.view.aim_origin()
		p.view.set_facing(atan2(-to.x, -to.z) + 0.3, 0.0)
		var yaw := p.view.yaw
		token.cue.won()
		_say(not await _until(func() -> bool: return token.cue._turning, 3.0) and p.view.yaw == yaw, title + ": none if it is in view")
		_walk_key(true)
		_say(not await _turns(p, token, from, 3.0), title + ": none for somebody walking")
		_walk_key(false)
		var foe := Node.new()
		add_child(foe)
		Game.enter_combat(foe)
		_say(not await _turns(p, token, from, 3.0) and not token.cue.visible, title + ": nor in a fight, and no mark either")
		Game.leave_combat(foe)
		foe.queue_free()
		Settings.values.reduce_motion = true
		_say(not await _turns(p, token, from, 3.0) and token.cue.visible, title + ": nor with less motion asked for, but the mark")
		Settings.values.reduce_motion = false
		var hidden := {TokenArcade = Vector3(32, 0.65, 27.2), RailwayToken = Vector3(23.6, 0.65, -28.0), TokenLake = Vector3(-6, 0.1, 5)}
		_say(not await _turns(p, token, hidden[title], 4.0) and token.cue.visible and not token.cue._seen, title + ": none from where it is hidden, but the mark")
	# After a load
	_say(Game.save(), "saved with three tokens out")
	level = await _again(p)
	p = level.player
	p.invulnerable = true
	for title: String in TOKENS:
		var token: HeightsToken = level.get_node_or_null("Play/" + title)
		if not Game.flag(TOKENS[title][2] if TOKENS[title][2] else HeightsToken.LAKE):
			continue
		_back_to(p, TOKENS[title][0], token)
		var yaw_was := p.view.yaw
		_say(await _until(func() -> bool: return token.cue.visible and token.cue._words.modulate.a > 0.2, 5.0) and not await _until(func() -> bool: return token.cue._turning, 3.0) and p.view.yaw == yaw_was, title + ": after a load it is marked still, and the view left alone")
		var before := _tokens()
		var got := await _take(p, token, {TokenArcade = Vector3(20.5, 0.6, 39.4), RailwayToken = Vector3(26.7, 0.6, -22.3), TokenLake = Vector3(-34, 0.19, 36.2)}[title])
		_say(got and not is_instance_valid(token) and _tokens() == before + 1, title + ": taken, counted once, and nothing is left of the mark")

func _tokens() -> int:
	return [&"heights_token_arcade", &"heights_token_golf", &"heights_token_lake"].filter(func(f: StringName) -> bool: return bool(Game.flag(f))).size()

## Three pictures of the mark and the words, for run.sh render: out of view, turned to it, and hidden. Kept in $OUT.
func _token_pictures(level: Level) -> void:
	var p := level.player
	var token: HeightsToken = level.get_node("Play/TokenArcade")
	var from: Vector3 = TOKENS.TokenArcade[0]
	Game.loadout.give_weapon(&"rivet_gun")
	_back_to(p, from, token)
	Game.set_flag(&"heights_arcade_done")
	for shot: String in ["away", "turned", "hidden"]:
		if shot == "hidden":
			_back_to(p, Vector3(32, 0.65, 27.2), token)
		await _until(func() -> bool: return token.cue._turning if shot == "turned" else false, 0.9 if shot == "away" else 2.5)
		if shot == "turned":
			await _until(func() -> bool: return not token.cue._turning, 3.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT").path_join(shot + ".png"))
		print("PROOF picture ", shot)

# ---- the turnstile: everybody in, nobody out before the parade is over (gate.gd) ------

const OUT_OF_HERE := Vector3(82, 0, 0)

## With the keys held, at the bars in every way anybody would try. The furthest east one got.
func _push(p: Player, from: Vector3, to: Vector3, keys: String, seconds: float) -> float:
	p.velocity = Vector3.ZERO
	p.global_position = from
	p.reset_physics_interpolation()
	var far := -INF
	for i in int(seconds * 60.0):
		var way := to - p.global_position
		p.view.set_facing(atan2(-way.x, -way.z), 0.0)
		Input.action_press(&"move_forward")
		if "s" in keys:
			Input.action_press(&"sprint")
		if "j" in keys and i % 42 < 6:
			Input.action_press(&"jump")
		else:
			Input.action_release(&"jump")
		if "c" in keys and i > 40:
			Input.action_press(&"crouch")
		await get_tree().physics_frame
		far = maxf(far, p.global_position.x)
	for a: StringName in [&"move_forward", &"sprint", &"crouch", &"jump"]:
		Input.action_release(a)
	return far

func _nobody_out(p: Player, when: String) -> void:
	for way: Array in [["straight at it", Vector3(55, 0.1, 0), Vector3(66, 0, 0), "s", 2.5], ["jumping", Vector3(55, 0.1, 0.3), Vector3(66, 0, 0.3), "sj", 4.0],
			["off the counter", Vector3(58.9, 1.2, 1.2), Vector3(66, 0, 1.2), "j", 3.0], ["off the other counter to the middle", Vector3(58.9, 1.2, -1.2), Vector3(61, 0, 0), "sj", 3.0],
			["off the ticket desk", Vector3(57.6, 1.2, -3.0), Vector3(66, 0, -1.8), "sj", 3.0], ["ducked", Vector3(55, 0.1, -0.5), Vector3(66, 0, -0.5), "c", 3.0]]:
		var far := await _push(p, way[1], way[2], way[3], way[4])
		_say(far < 59.4, "%s, nobody gets out %s: %.2f" % [when, way[0], far])

func _gate(level: Level) -> void:
	var p := level.player
	var gate: HeightsGate = level.get_node("Play/Gate")
	_say(p.global_position.x > 78.0 and not level.finished, "one begins in the passage, and it ends nothing")
	var far := await _push(p, Vector3(82, 0.1, 0), Vector3(50, 0, 0), "s", 6.0)
	_say(p.global_position.x < 57.0, "in on foot, to %.1f" % p.global_position.x)
	await _until(func() -> bool: return gate._wide == 0.0, 2.0)
	_say(not gate._shape.disabled and gate._wide == 0.0, "it shuts behind them")
	await _nobody_out(p, "at the start")
	# Set down outside after all
	far = await _push(p, Vector3(64, 0.1, 0.5), Vector3(50, 0, 0), "", 4.0)
	_say(p.global_position.x < 58.0 and far < 65.0, "whoever is out there comes in again, to %.1f" % p.global_position.x)
	for spot: float in [59.0, 59.6, 60.2]:
		await _push(p, Vector3(spot, 0.1, 0), Vector3(50, 0, 0), "", 3.0)
		_say(p.global_position.x < 57.5, "nobody is stuck in the doorway at %.1f" % spot)
	# Dead, and loaded again
	(level.get_node("Play/CheckGate") as Checkpoint).activate()
	level = await _again(p)
	p = level.player
	gate = level.get_node("Play/Gate")
	p.invulnerable = true
	_say(p.global_position.x < 59.0, "after a death one stands inside, at %.1f" % p.global_position.x)
	await _nobody_out(p, "after a death")
	for flag: StringName in [&"heights_seen", &"heights_arcade_done", &"heights_token_arcade", &"heights_token_lake", &"puzzle_railway"]:
		Game.set_flag(flag)
	p.global_position = Vector3(30, 0.1, 0)
	await get_tree().physics_frame
	Game.set_flag(&"heights_token_golf")
	await _until(func() -> bool: return bool(Game.flag(&"said_dh_parade")), 12.0)
	_say(Game.objective == "Go to the promenade for the parade" and _bearing(p) == "BearingParade" and Game.flag(&"said_dh_parade"), "three tokens: '%s', %s, and the loudspeaker calls" % [Game.objective, _bearing(p)])
	await _nobody_out(p, "with three tokens")
	# The parade is won
	var parade: HeightsParade = level.get_node("Play/Parade")
	(level.get_node("Play/CheckParade") as Checkpoint).activate()
	p.global_position = Vector3(56, 0.1, 0)
	parade._finish()
	_say(Game.objective == "Go back down the stairs to the Kettle" and _bearing(p) == "BearingOut", "the parade is over: '%s', %s" % [Game.objective, _bearing(p)])
	var t := 0.0
	while not gate.open and t < 20.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	_say(gate.open and t > 9.5 and gate._lamps.visible, "the gate frees itself after %.1f s" % t)
	_say(await _until(func() -> bool: return bool(Game.flag(&"said_dh_leave")), 6.0), "and the loudspeaker says so")
	parade._leave_float()
	await _leave_on_foot(level, "with the gate open", Vector3(56, 0.1, 0))

## From wherever they stand, by the promenade, to the end of the passage.
func _leave_on_foot(level: Level, when: String, from: Vector3) -> void:
	var p := level.player
	p.global_position = from
	var way: Array[Vector3] = [Vector3(56, 0, 0), Vector3(70, 0, 0), OUT_OF_HERE]
	if from.y > 2.0:
		way = [Vector3(6, 3.4, -16), Vector3(6, 0, -3), Vector3(30, 0, 0), Vector3(56, 0, 0), Vector3(70, 0, 0), OUT_OF_HERE]
	for to in way:
		var t := 0.0
		while Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length() > 1.2 and t < 15.0 and not level.finished:
			var off := to - p.global_position
			p.view.set_facing(atan2(-off.x, -off.z), 0.0)
			Input.action_press(&"move_forward")
			Input.action_press(&"sprint")
			await get_tree().physics_frame
			t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	_say(await _until(func() -> bool: return level.finished, 3.0), "%s the level ends at the end of the passage, at %s" % [when, p.global_position.snapped(Vector3.ONE * 0.1)])

## Saves from before the way out was moved: the parade over, the tokens paid or not, and somebody up at the cable station.
func _old_saves(level: Level) -> void:
	for paid: bool in [false, true]:
		var when := "an old save, tokens %s:" % ("in the slot" if paid else "in the pocket")
		var p := level.player
		for flag: StringName in [&"heights_seen", &"heights_arcade_done", &"heights_token_arcade", &"heights_token_lake", &"puzzle_railway", &"heights_token_golf", &"heights_all_tokens", &"heights_parade_done"]:
			Game.set_flag(flag)
		Game.set_flag(&"heights_paid", paid)
		(level.get_node("Play/CheckParade") as Checkpoint).activate()
		Game.save()
		var data := SaveFile.read()
		data.level_states.heights["Play/TokenSlot"] = paid
		SaveFile.write(data)
		level = await _again(p)
		p = level.player
		var gate: HeightsGate = level.get_node("Play/Gate")
		_say(gate.open and gate._shape.disabled and Game.objective == HeightsLevel.goal() and _bearing(p) == "BearingOut" and not level.finished, "%s the gate is open, '%s', %s" % [when, Game.objective, _bearing(p)])
		_say(not (level.get_node("Play/ToKettle") as WayBack).can_use(p), when + " the plate does not lead round the end of the level")
		if not paid:
			p.global_position = Vector3(6, 3.5, -27)
			_say(_bearing(p) == "BearingOut", when + " the way leads out from the station too")
		else:
			await _leave_on_foot(level, when, Vector3(6, 3.5, -27))

## Up the stairs again after it all, to look round: nothing begins anew, and the plate by the door leads down again.
func _arrive(_level: Level) -> void:
	for flag: StringName in [&"heights_seen", &"heights_arcade_done", &"heights_gallery_won", &"heights_token_arcade", &"heights_token_lake", &"puzzle_railway", &"heights_token_golf", &"heights_all_tokens", &"heights_parade_done", &"said_dh_parade", &"said_dh_leave", &"saved_dobbs"]:
		Game.set_flag(flag)
	Game.note_cleared(&"heights", Vector2i.ZERO)
	Game.start_level(&"kettle", Game.place_of("kettle", 1))
	await _until(func() -> bool: return is_instance_valid(Game.level) and Game.level_id == &"kettle" and not Game.is_busy() and Game.checkpoint_id != "", 30.0)
	var below := Game.checkpoint_id
	print("PROOF the Kettle, visit %s, at %s" % [Game.level.get(&"visit"), below])
	await _until(func() -> bool: return Game.leads_back(&"heights", "Play/CheckStairs"), 10.0)
	Game.go_through(&"heights", "Play/CheckStairs", below)
	await _until(func() -> bool: return Game.level_id == &"heights" and is_instance_valid(Game.level) and not Game.is_busy(), 30.0)
	var level: Level = Game.level
	var p := level.player
	for i in 300:
		await get_tree().physics_frame
	_say(not level.finished and Game.level == level and p.global_position.distance_to(Vector3(81.6, 0, 0)) < 1.0, "come again one stands in the passage, at %s, and is not taken out" % p.global_position.snapped(Vector3.ONE * 0.1))
	_say((level.get_node("Play/Gate") as HeightsGate).open, "the gate is open")
	for to: Vector3 in [Vector3(70, 0, 0), Vector3(56, 0, 0), Vector3(2, 0, 0)]:
		await _walk_to(p, to)
	_say(p.global_position.x < 4.0, "in to the middle of the promenade, at %s" % p.global_position.snapped(Vector3.ONE * 0.1))
	for i in 240:
		await get_tree().physics_frame
	var fights := level.find_children("*", "EncounterZone", true, false).filter(func(z: EncounterZone) -> bool: return z.running)
	_say(not fights and not (level.get_node("Play/Parade") as HeightsParade)._started and not Story.in_cutscene and not level.finished, "nothing has begun anew: %s" % [fights])
	for to: Vector3 in [Vector3(30, 0, 0), Vector3(56, 0, 0), Vector3(70, 0, 0), Vector3(82.4, 0, 0.6)]:
		await _walk_to(p, to)
	for i in 60:
		await get_tree().physics_frame
	_say(not level.finished and not Game.is_busy(), "at the door again nobody is taken out unasked")
	var back := level.get_node("Play/ToKettle") as WayBack
	var at := back.use_point() - p.view.aim_origin()
	p.view.set_facing(atan2(-at.x, -at.z), atan2(at.y, Vector2(at.x, at.z).length()))
	for i in 10:
		await get_tree().physics_frame
	_say(p.interact.target == back, "the plate is in reach: '%s'" % back.prompt(p))
	_key(true)
	await _until(func() -> bool: return Game.is_busy(), 3.0)
	_key(false)
	_say(await _until(func() -> bool: return Game.level_id == &"kettle" and not Game.is_busy(), 30.0) and not Game.looking and Game.checkpoint_id == below, "and leads down to the Kettle, at %s" % Game.checkpoint_id)

func _walk_to(p: Player, to: Vector3) -> void:
	var t := 0.0
	while Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length() > 1.2 and t < 20.0:
		var off := to - p.global_position
		p.view.set_facing(atan2(-off.x, -off.z), 0.0)
		Input.action_press(&"move_forward")
		Input.action_press(&"sprint")
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")

## Up in a car during the rescue, with nobody left at the lever, one comes down again.
func _rider(level: Level) -> void:
	var p := level.player
	var w := get_tree().get_first_node_in_group(&"heights_wheel") as HeightsWheel
	w.fight = null
	p.global_position = w.to_global(w.booth) + Vector3(0, 0.1, 1.5)
	await get_tree().physics_frame
	w._pull(p)
	# In by the open gate, at the bottom
	await _until(func() -> bool: return w._cars.any(func(c: Node3D) -> bool: return c.position.y < -HeightsWheel.RADIUS + 0.15 and c.position.z < 0.0), 30.0)
	var car: AnimatableBody3D = w._cars.filter(func(c: Node3D) -> bool: return c.position.y < -HeightsWheel.RADIUS + 0.15)[0]
	p.global_position = car.global_position + Vector3(0, -HeightsWheel.HANG + 0.05, 0)
	p.velocity = Vector3.ZERO
	var far := 0.0
	var high := 0.0
	var stood := 0.0
	var worst := 0.0
	var t := 0.0
	while t < 170.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		far = maxf(far, p.global_position.distance_to(w.to_global(w.booth)))
		high = maxf(high, p.global_position.y)
		stood = stood + 1.0 / 60.0 if w.speed == 0.0 else 0.0
		worst = maxf(worst, stood)
		if high > 15.0 and car.position.y < -HeightsWheel.RADIUS + 0.9:
			break
	_say(far > HeightsWheel.LEASH and high > 18.0 and Game.flag(&"saved_dobbs"), "a rider goes %.0f m from the lever, %.0f m up, and Mr Dobbs is saved" % [far, high])
	_say(worst < 8.0 and (w._gates[w._cars.find(car)][0] as CollisionShape3D).disabled and p.global_position.y < 2.0, "it stands at most %.1f s, and after %.0f s they are down with the gate open, at %.1f" % [worst, t, p.global_position.y])

## Left to itself with somebody up in a car, it brings them down before it stops.
func _coast(level: Level) -> void:
	var p := level.player
	var w := get_tree().get_first_node_in_group(&"heights_wheel") as HeightsWheel
	p.global_position = Vector3(-10, 0.1, 0)
	var car := w._cars[8]
	for i in 10:
		await get_tree().physics_frame
	_say(w.speed == 0.0, "nobody has pulled the lever, and it stands")
	p.global_position = car.global_position + Vector3(0, -HeightsWheel.HANG + 0.05, 0)
	p.velocity = Vector3.ZERO
	var from := p.global_position.y
	var down := await _until(func() -> bool: return car.position.y < -HeightsWheel.RADIUS + 1.0, 130.0)
	for i in 180:
		await get_tree().physics_frame
	_say(down and p.global_position.y < 2.5, "somebody up at %.1f with nobody at the lever is brought down, to %.1f; speed %.3f" % [from, p.global_position.y, w.speed])

## The roof of the way in, behind the front, has no way out: nobody may get there, and the only place high enough is the helter-skelter.
func _roof(level: Level) -> void:
	var p := level.player
	var best := Vector3.ZERO
	var on_top := 0
	for aim: Vector3 in [Vector3(59.6, 0, 9.2), Vector3(59.6, 0, 8.0), Vector3(59.6, 0, 6.0), Vector3(61.5, 0, 10.0)]:
		for run: int in [8, 14, 20, 26]:
			var off := (aim - Vector3(50, 0, 14.5)).normalized()
			p.global_position = Vector3(50, 7.3, 14.5) - off * 1.2
			p.velocity = Vector3.ZERO
			p.view.set_facing(atan2(-off.x, -off.z), 0.0)
			Input.action_press(&"move_forward")
			Input.action_press(&"sprint")
			for i in 200:
				if i > 2 and i % run == 0:
					Input.action_press(&"jump")
				else:
					Input.action_release(&"jump")
				await get_tree().physics_frame
				if p.global_position.y < 4.0:
					break
				if p.global_position.x > best.x:
					best = p.global_position
			Input.action_release(&"move_forward")
			Input.action_release(&"sprint")
			Input.action_release(&"jump")
			on_top += int(p.global_position.y > 4.0 and p.global_position.x > 58.5)
	_say(on_top == 0, "of 16 jumps from the helter-skelter %d end up on the front, the farthest above 4 m at %s" % [on_top, best])
