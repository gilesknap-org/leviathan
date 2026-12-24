extends SceneTree
# Which bits of floor near a point join up: run.sh headless --script res://levels/topside/test/nav_dump.gd -- x z r y0 y1
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var nav: NavigationMesh = load("res://levels/topside/nav.res")
	var v := nav.get_vertices()
	var mid := Vector2(float(a[0]), float(a[1]))
	var root := {}
	var find := func(k: Vector3i) -> Vector3i:
		while root.get(k, k) != k:
			k = root[k]
		return k
	var near: Array[PackedInt32Array] = []
	for i in nav.get_polygon_count():
		var p := nav.get_polygon(i)
		var c := Vector3.ZERO
		for j in p:
			c += v[j] / p.size()
		if Vector2(c.x, c.z).distance_to(mid) > float(a[2]) or c.y < float(a[3]) or c.y > float(a[4]):
			continue
		near.append(p)
		var first: Vector3i = Vector3i((v[p[0]] * 20.0).round())
		for j in p:
			var k := Vector3i((v[j] * 20.0).round())
			if not root.has(k):
				root[k] = k
			root[find.call(k)] = find.call(first)
	var bits := {}
	for p in near:
		var r: Vector3i = find.call(Vector3i((v[p[0]] * 20.0).round()))
		var box: AABB = bits.get(r, [AABB(v[p[0]], Vector3.ZERO), 0])[0]
		for j in p:
			box = box.expand(v[j])
		bits[r] = [box, bits.get(r, [0, 0])[1] + 1]
	for r: Vector3i in bits:
		print("%d polygons, %s to %s" % [bits[r][1], (bits[r][0] as AABB).position.snapped(Vector3.ONE * 0.01), (bits[r][0] as AABB).end.snapped(Vector3.ONE * 0.01)])
	quit()
