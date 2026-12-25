extends Node
# Reads a level without starting it: see plan_dump.gd.

const STEP := 1.0
const FINE := 0.2

func _at(node: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node:
		if node is Node3D:
			t = (node as Node3D).transform * t
		node = node.get_parent()
	return t

func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

func level(id: String) -> Dictionary:
	var folder := "res://levels/%s/" % id
	# Never put in the tree: nothing in it may start.
	var top: Node = (load(folder + id + ".tscn") as PackedScene).instantiate()
	var out := {id = id, title = top.get("title"), zones = [], secrets = [], doors = [], ladders = [], waters = [], links = [], stairs = [], puzzles = [], spots = [], start = null}
	for node: Node in top.find_children("*", "", true, false):
		var t := _at(node)
		var about := {name = String(node.name), key = String(top.get_path_to(node)), pos = _v(t.origin), yaw = rad_to_deg(t.basis.get_euler().y)}
		if node is Zone:
			out.zones.append(about.merged({size = _v(node.size), title = node.title, announce = node.announce, shapes = _shapes(node)}))
		elif node is Secret:
			out.secrets.append(about.merged({size = _v(node.size), title = node.title, shapes = _shapes(node)}))
		elif node is Door:
			out.doors.append(about.merged({size = _v(node.size)}))
		elif node is Ladder:
			out.ladders.append(about.merged({size = _v(node.size)}))
		elif node is PuzzleRoom:
			out.puzzles.append(about.merged({id = String(node.id), size = _v(node.size)}))
		elif node is NavigationLink3D:
			out.links.append({a = _v(t * node.start_position), b = _v(t * node.end_position), kind = String(node.get_meta(&"kind", &"")), both = node.bidirectional})
		elif node.has_meta(&"depth") and node is MeshInstance3D and node.mesh is PlaneMesh:
			var half: Vector2 = node.mesh.size * 0.5
			out.waters.append({y = t.origin.y, x0 = t.origin.x - half.x, x1 = t.origin.x + half.x, z0 = t.origin.z - half.y, z1 = t.origin.z + half.y, kind = String(node.get_meta(&"kind"))})
		elif node is Interactable or node is Checkpoint:
			# Where the makers put things, people are meant to come.
			out.spots.append(about.pos)
		elif node.name == "PlayerStart":
			out.start = about.pos
	top.free()
	var geo: Node = (load(folder + "geo.scn") as PackedScene).instantiate()
	for flight: MeshInstance3D in geo.find_children("Stairs*", "MeshInstance3D", true, false):
		out.stairs.append(_flight(flight))
	geo.free()
	var nav: NavigationMesh = load(folder + "nav.res")
	out.verts = Array(nav.get_vertices()).map(_v)
	out.polys = range(nav.get_polygon_count()).map(func(p: int) -> Array: return Array(nav.get_polygon(p)))
	out.clear = []
	out.walls = []
	out.ground = await _ground(folder, nav, out.clear, out.walls)
	return out

## Foot and top of a flight of stairs, from its mesh: the lowest step, and the end of the rail or the last step.
func _flight(node: MeshInstance3D) -> Dictionary:
	var t := _at(node)
	var all: Array = Array(node.mesh.get_faces()).map(func(v: Vector3) -> Vector3: return t * v)
	var low := INF
	var high := -INF
	for v: Vector3 in all:
		low = minf(low, v.y)
		high = maxf(high, v.y)
	var ends := {foot = Vector3.ZERO, top = Vector3.ZERO}
	for end: String in ends:
		var near := all.filter(func(v: Vector3) -> bool: return v.y < low + 0.12 if end == "foot" else v.y > high - 0.06)
		for v: Vector3 in near:
			ends[end] += v / near.size()
	return {foot = _v(ends.foot), top = _v(ends.top)}

func _shapes(volume: Node) -> int:
	return volume.find_children("*", "CollisionShape3D", true, false).size() + volume.find_children("*", "CollisionPolygon3D", true, false).size()

## What each polygon lies on: [polygon, x, y, z, 1 for something built]. Rock and what was built are two scenes.
func _ground(folder: String, nav: NavigationMesh, clear: Array, walls: Array) -> Array:
	var made := {}
	var stage := Node3D.new()
	add_child(stage)
	for part: String in ["rock", "geo"]:
		var piece: Node = (load(folder + part + ".scn") as PackedScene).instantiate()
		stage.add_child(piece)
		for body: Node in piece.find_children("*", "CollisionObject3D", true, false):
			made[body] = part == "geo"
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := stage.get_world_3d().direct_space_state
	var points := nav.get_vertices()
	var out := []
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var flat := PackedVector2Array()
		var middle := Vector3.ZERO
		for v in poly:
			flat.append(Vector2(points[v].x, points[v].z))
			middle += points[v] / poly.size()
		var spots: Array[Vector3] = [middle]
		var box := Rect2(flat[0], Vector2.ZERO)
		for c in flat:
			box = box.expand(c)
		for i in range(ceili(box.position.x / STEP), floori(box.end.x / STEP) + 1):
			for k in range(ceili(box.position.y / STEP), floori(box.end.y / STEP) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(i, k) * STEP, flat):
					spots.append(Vector3(i * STEP, _height(points, poly, Vector2(i, k) * STEP), k * STEP))
		for spot in spots:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 1.2, 1))
			out.append([p] + _v(spot) + [int(made.get(hit.get("collider"), false))])
	clear.append_array(_clear(space, nav, out, walls))
	stage.queue_free()
	return out

## Built rooms as they are above the furniture: from the walkable floor outwards at head height until something is in the way.
## [x, z, polygon] in steps of FINE. `walls` gets what stopped it: [x, z, way x, way z, polygon].
func _clear(space: PhysicsDirectSpaceState3D, nav: NavigationMesh, ground: Array, walls: Array) -> Array:
	var built := {}
	for g: Array in ground:
		built[g[0]] = built.get(g[0], 0) + (1 if g[4] else -1)
	var points := nav.get_vertices()
	var got := {}
	var edge: Array = []
	for p: int in built:
		if built[p] <= 0:
			continue
		var poly := nav.get_polygon(p)
		var flat := PackedVector2Array()
		var box := Rect2(Vector2(points[poly[0]].x, points[poly[0]].z), Vector2.ZERO)
		for v in poly:
			flat.append(Vector2(points[v].x, points[v].z))
			box = box.expand(flat[-1])
		for i in range(ceili(box.position.x / FINE), floori(box.end.x / FINE) + 1):
			for k in range(ceili(box.position.y / FINE), floori(box.end.y / FINE) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(i, k) * FINE, flat):
					var y := _height(points, poly, Vector2(i, k) * FINE)
					var cell := Vector3i(i, roundi(y / 1.5), k)
					if not got.has(cell):
						got[cell] = p
						edge.append([i, k, y, p])
	var out := []
	for step in int(2.0 / FINE):
		var next := []
		for e: Array in edge:
			var from := Vector3(e[0] * FINE, e[2] + 2.25, e[1] * FINE)
			for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var cell := Vector3i(e[0] + way.x, roundi(e[2] / 1.5), e[1] + way.y)
				var to := from + Vector3(way.x, 0, way.y) * FINE
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty():
					walls.append([e[0], e[1], way.x, way.y, e[3]])
					continue
				if got.has(cell):
					continue
				# Out of a window or over a rail there is no floor at this height.
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 2.45, 1))
				if down.is_empty():
					continue
				got[cell] = e[3]
				next.append([cell.x, cell.z, e[2], e[3]])
				out.append([cell.x, cell.z, e[3]])
		edge = next
	return out

func _height(points: PackedVector3Array, poly: PackedInt32Array, at: Vector2) -> float:
	for i in range(1, poly.size() - 1):
		var a := points[poly[0]]
		var b := points[poly[i]]
		var c := points[poly[i + 1]]
		if Geometry2D.point_is_inside_triangle(at, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)):
			var n := (b - a).cross(c - a)
			return a.y - (n.x * (at.x - a.x) + n.z * (at.y - a.z)) / n.y if absf(n.y) > 0.001 else a.y
	return points[poly[0]].y

## The creature asleep, seen from above: its triangles, in the metres of its own scene.
func body() -> Dictionary:
	var top: Node = (load("res://models/setpieces/leviathan.glb") as PackedScene).instantiate()
	var parts := []
	for node: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		var t := _at(node)
		var flat := []
		for v in node.mesh.get_faces():
			flat.append_array(_v(t * v))
		parts.append({name = String(node.name), faces = flat})
	top.free()
	return {parts = parts}
