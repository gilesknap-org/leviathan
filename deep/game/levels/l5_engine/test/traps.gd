extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/traps.gd : places a player can drop, jump or climb to and never leave.
# Follows the floor, the links, falls of any height (they do not hurt) and climbs of up to 2 m, from the balcony outwards; then asks of each place whether
# the same moves lead back to the balcony, or, on the way out, to the rope.

const HOME := Vector3(0, 24, 49)
const ROPE := Vector3(-106, 157, -174)
const CELL := 0.4
const CLIMB := 2.0
const BARE := 10000000

var _space: PhysicsDirectSpaceState3D
var _isle := PackedInt32Array()
var _grid := {}
var _info := {}
var _ahead := {}
var _nowhere := {}
var _spots := {}
var _ball := PhysicsShapeQueryParameters3D.new()
var _todo: Array[Array] = []
var _deaths: Array[AABB] = []

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var level: Node = (load("res://levels/l5_engine/l5_engine.tscn") as PackedScene).instantiate()
	level.set("viewing", true)
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	for i in 8:
		await physics_frame
	var ball := SphereShape3D.new()
	ball.radius = 0.32
	_ball.shape = ball
	_ball.collision_mask = 1
	_space = (level as Node3D).get_world_3d().direct_space_state
	for n: Node3D in level.find_children("*", "Area3D", true, false):
		if n.is_in_group(&"hazard") and "size" in n and n.get("damage") > 1000.0:
			var size: Vector3 = n.get("size")
			_deaths.append(n.global_transform * AABB(-size * 0.5, size))
	var nav: NavigationMesh = load("res://levels/l5_engine/nav.res")
	_map(nav)
	for link: NavigationLink3D in level.find_children("*", "NavigationLink3D", true, false):
		var a := _at(link.global_transform * link.start_position, 2.0)
		var b := _at(link.global_transform * link.end_position, 2.0)
		_join(a, b, link.global_transform * link.start_position, link.global_transform * link.end_position)
		if link.bidirectional:
			_join(b, a, link.global_transform * link.end_position, link.global_transform * link.start_position)
	_edges(nav)
	# Bare ledges are stepped off again from where the player lands on them
	while _todo:
		var next: Array = _todo.pop_back()
		_leap(next[0], next[1])
	var home := _at(HOME, 2.0)
	var rope := _at(ROPE, 3.0)
	var seen := _flood([home], _ahead)
	var back := {}
	for a: int in _ahead:
		for b: int in _ahead[a]:
			(back.get_or_add(b, {}) as Dictionary)[a] = true
	var free := _flood([home, rope], back)
	print("TRAP islands %d, a player can be on %d, home %d rope %d, rope reached %s" % [_info.size(), seen.size(), home, rope, seen.has(rope)])
	var bare: Array = seen.keys().filter(func(i: int) -> bool: return i >= BARE and not free.has(i) and _spots[i].x > -108.0)
	var bad: Array = seen.keys().filter(func(i: int) -> bool: return i < BARE and not free.has(i))
	bad.sort_custom(func(a: int, b: int) -> bool: return _info[a][0] > _info[b][0])
	for i: int in bad:
		var how: Array = seen[i]
		var box: AABB = _info[i][1]
		print("TRAP %6.1f m2  x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f  from %s to %s" % [_info[i][0], box.position.x, box.end.x, box.position.y, box.end.y, box.position.z, box.end.z, how[0], how[1]])
	print("TRAP bare spots with no way off: %d of %d" % [bare.size(), _spots.size()])
	for i: int in bare:
		print("TRAP   bare %s from %s" % [_spots[i], seen[i][0]])
	quit()

func _join(a: int, b: int, from: Vector3, to: Vector3) -> void:
	if a >= 0 and b >= 0 and a != b:
		var out: Dictionary = _ahead.get_or_add(a, {})
		if not out.has(b):
			out[b] = [from.snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1)]

func _flood(start: Array, ways: Dictionary) -> Dictionary:
	var seen := {}
	for s: int in start:
		seen[s] = [Vector3.ZERO, Vector3.ZERO]
	var todo := start.duplicate()
	while todo:
		var i: int = todo.pop_back()
		var out: Dictionary = ways.get(i, {})
		for b: int in out:
			if not seen.has(b):
				seen[b] = out[b]
				todo.append(b)
	return seen

## Which island each half-metre of floor belongs to.
func _map(nav: NavigationMesh) -> void:
	var v := nav.get_vertices()
	_isle.resize(v.size())
	for i in v.size():
		_isle[i] = i
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		for k in range(1, poly.size()):
			_isle[_find(poly[k])] = _find(poly[0])
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var id := _find(poly[0])
		var entry: Array = _info.get_or_add(id, [0.0, AABB(v[poly[0]], Vector3.ZERO)])
		for i in poly:
			entry[1] = (entry[1] as AABB).expand(v[i])
		for k in range(1, poly.size() - 1):
			var a := v[poly[0]]
			var b := v[poly[k]]
			var c := v[poly[k + 1]]
			entry[0] += (b - a).cross(c - a).length() * 0.5
			var n := ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / (CELL * 0.7)) + 1
			for s in n + 1:
				for t in n + 1 - s:
					var q := a + (b - a) * s / n + (c - a) * t / n
					var cell: Array = _grid.get_or_add(Vector2i(floori(q.x / CELL), floori(q.z / CELL)), [])
					if cell.is_empty() or not cell.any(func(e: Vector2) -> bool: return int(e.y) == id and absf(e.x - q.y) < 0.3):
						cell.append(Vector2(q.y, id))

func _find(i: int) -> int:
	while _isle[i] != i:
		_isle[i] = _isle[_isle[i]]
		i = _isle[i]
	return i

func _at(p: Vector3, reach := 0.9) -> int:
	var best := -1
	var near := reach
	var n := ceili(reach / CELL)
	var here := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			for e: Vector2 in _grid.get(here + Vector2i(x, z), []):
				var d := Vector3(x * CELL, (e.x - p.y) * 0.8, z * CELL).length()
				if d < near:
					near = d
					best = int(e.y)
	return best

func _edges(nav: NavigationMesh) -> void:
	var v := nav.get_vertices()
	var used := {}
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			used[key] = used.get(key, 0) + 1
	for key: Vector2i in used:
		if used[key] > 1:
			continue
		var a := v[key.x]
		var b := v[key.y]
		var id := _find(key.x)
		var n := maxi(1, roundi(a.distance_to(b) / 0.7))
		for s in n:
			_leap(id, a.lerp(b, (s + 0.5) / n))

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

## Moves a ball as wide as the player from a to b and returns how far it got, 0 to 1.
func _pass(a: Vector3, b: Vector3) -> float:
	_ball.transform.origin = a
	_ball.motion = b - a
	return _space.cast_motion(_ball)[0]

func _leap(id: int, p: Vector3) -> void:
	# Over, across, or crouched under
	for up: float in [CLIMB + 0.3, 1.3, 0.75]:
		if not _ray(p + Vector3.UP * 0.3, p + Vector3.UP * up):
			_across(id, p, p + Vector3.UP * up)

func _across(id: int, p: Vector3, top: Vector3) -> void:
	for turn in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
		var room := 9.0 * _pass(top, top + way * 9.0)
		for d: float in [0.7, 1.4, 2.4, 3.6, 6.0, 9.0]:
			if d > room:
				break
			var from := top + way * d
			var fell := 150.0 * _pass(from, from + Vector3.DOWN * 150.0)
			if fell > 149.0:
				continue
			var under := from + Vector3.DOWN * fell
			var hit := _ray(under, under + Vector3.DOWN * 0.9)
			if hit.is_empty():
				continue
			var q: Vector3 = hit.position
			# A long leap needs a long fall
			if d > 3.6 and p.y - q.y < (4.0 if d < 7.0 else 9.0):
				continue
			if _deaths.any(func(box: AABB) -> bool: return box.has_point(q + Vector3.UP * 0.5)):
				continue
			var to := _at(q)
			if to >= 0:
				_join(id, to, p, q)
			elif (hit.normal as Vector3).y > 0.7:
				var cell := Vector3i((q / 1.2).round())
				if not _nowhere.has(cell):
					_nowhere[cell] = BARE + _nowhere.size()
					_spots[_nowhere[cell]] = q.snapped(Vector3.ONE * 0.1)
					_todo.append([_nowhere[cell], q])
				_join(id, _nowhere[cell], p, q)
