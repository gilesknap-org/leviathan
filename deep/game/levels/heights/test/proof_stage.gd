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
