extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/nav.gd : islands of the navigation mesh, biggest first, and which one each mark stands on.

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var nav: NavigationMesh = load("res://levels/l5_engine/nav.res")
	var v := nav.get_vertices()
	var parent := PackedInt32Array()
	parent.resize(v.size())
	for i in v.size():
		parent[i] = i
	var find := func(i: int) -> int:
		while parent[i] != i:
			parent[i] = parent[parent[i]]
			i = parent[i]
		return i
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		for k in range(1, poly.size()):
			parent[find.call(poly[k])] = find.call(poly[0])
	var isles := {}
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var id: int = find.call(poly[0])
		var entry: Array = isles.get_or_add(id, [0.0, AABB(v[poly[0]], Vector3.ZERO)])
		for k in range(1, poly.size() - 1):
			entry[0] += (v[poly[k]] - v[poly[0]]).cross(v[poly[k + 1]] - v[poly[0]]).length() * 0.5
		for i in poly:
			entry[1] = (entry[1] as AABB).expand(v[i])
	var order := isles.values()
	if "routes" in OS.get_cmdline_user_args():
		_routes(nav, v, find)
		quit()
		return
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e: Array in order.slice(0, 40):
		var b: AABB = e[1]
		print("%7.1f m2   x %6.1f %6.1f   y %6.1f %6.1f   z %6.1f %6.1f" % [e[0], b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])
	quit()

## Along each route: where the mesh is missing, and where it changes island (a link must bridge that).
func _routes(nav: NavigationMesh, v: PackedVector3Array, find: Callable) -> void:
	var tris: Array[Array] = []
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var box := AABB(v[poly[0]], Vector3.ZERO)
		for i in poly:
			box = box.expand(v[i])
		tris.append([box.grow(1.2), poly, find.call(poly[0])])
	var routes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/l5_engine/test/routes.json"))
	for id: String in routes:
		var way: Array = routes[id]
		var last := -1
		var gap := 0.0
		var from := Vector3.ZERO
		var out := ""
		for k in way.size() - 1:
			var a := Vector3(way[k][0], way[k][1], way[k][2])
			var b := Vector3(way[k + 1][0], way[k + 1][1], way[k + 1][2])
			var n := maxi(1, ceili(a.distance_to(b)))
			for i in n:
				var q := a.lerp(b, float(i) / n)
				var best := 9.0
				var isle := -1
				for t: Array in tris:
					if not (t[0] as AABB).has_point(q):
						continue
					var poly: PackedInt32Array = t[1]
					for j in range(1, poly.size() - 1):
						var c := Geometry3D.get_closest_point_to_segment(q, v[poly[j]], v[poly[j + 1]])
						var hit: Variant = Geometry3D.ray_intersects_triangle(q + Vector3.UP * 2.0, Vector3.DOWN, v[poly[0]], v[poly[j]], v[poly[j + 1]])
						var d: float = minf(q.distance_to(c), absf((hit as Vector3).y - q.y) if hit != null else 9.0)
						if d < best:
							best = d
							isle = t[2]
				if best > 1.0:
					if gap == 0.0:
						from = q
					gap += a.distance_to(b) / n
				else:
					if gap > 0.0:
						out += "\n    no floor from %s for %.1f m" % [from.snappedf(0.1), gap]
					gap = 0.0
					if last >= 0 and isle != last:
						out += "\n    new island at %s" % q.snappedf(0.1)
					last = isle
		if gap > 0.0:
			out += "\n    no floor from %s to the end" % from.snappedf(0.1)
		print("ROUTE %s: %s" % [id, "whole" if out == "" else out])
