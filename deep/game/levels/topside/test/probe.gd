extends SceneTree
# Heights of everything solid in a grid, highest under a ceiling: probe.gd -- x0 x1 z0 z1 step ceiling; and the floor polygons there
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := Array(OS.get_cmdline_user_args()).map(func(s: String) -> float: return float(s))
	for part: String in ["rock", "geo"]:
		root.add_child((load("res://levels/topside/%s.scn" % part) as PackedScene).instantiate())
	for i in 4:
		await physics_frame
	var space := root.get_world_3d().direct_space_state
	var z: float = a[2]
	while z <= a[3]:
		var line := "%7.2f " % z
		var x: float = a[0]
		while x <= a[1]:
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, a[5], z), Vector3(x, a[5] - 30, z), 0xffffffff))
			line += "%6.2f%s" % [h.position.y, "" if String(h.collider.name).contains("stone") else "*"] if h else "   -  "
			x += a[4]
		print(line)
		z += a[4]
	var nav: NavigationMesh = load("res://levels/topside/nav.res")
	var v := nav.get_vertices()
	for i in nav.get_polygon_count():
		var p := nav.get_polygon(i)
		var c := Vector3.ZERO
		for j in p:
			c += v[j] / p.size()
		if c.x > a[0] and c.x < a[1] and c.z > a[2] and c.z < a[3] and c.y < a[5] and c.y > a[5] - 3.5:
			print("POLY ", Array(p).map(func(j: int) -> Vector3: return v[j].snapped(Vector3.ONE * 0.1)))
	quit()
