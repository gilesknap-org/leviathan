extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/stuck.gd : every patch of floor a player could end up on, and whether they can get off it again.
# A patch passes if there is a way to the balcony, or, on the way out (north and west of the chamber, high up), to the rope.

const HOME := Vector3(0, 24, 49)
const ROPE := Vector3(-106, 157, -174)

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var nav: NavigationMesh = load("res://levels/l5_engine/nav.res")
	var map := WorldNav.add(stage, nav)
	var level: Node = (load("res://levels/l5_engine/l5_engine.tscn") as PackedScene).instantiate()
	var links: Node = level.find_child("Links", true, false)
	links.owner = null
	links.get_parent().remove_child(links)
	stage.add_child(links)
	level.free()
	var before := NavigationServer3D.map_get_iteration_id(map)
	while NavigationServer3D.map_get_iteration_id(map) == before:
		await physics_frame
	for i in 6:
		await physics_frame
	var v := nav.get_vertices()
	var up := PackedInt32Array()
	up.resize(v.size())
	for i in v.size():
		up[i] = i
	var find := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		for k in range(1, poly.size()):
			up[find.call(poly[k])] = find.call(poly[0])
	var isles := {}
	for p in nav.get_polygon_count():
		var poly := nav.get_polygon(p)
		var e: Array = isles.get_or_add(find.call(poly[0]), [0.0, Vector3.ZERO, 0.0, AABB(v[poly[0]], Vector3.ZERO)])
		var c := Vector3.ZERO
		var area := 0.0
		for i in poly:
			c += v[i] / poly.size()
			e[3] = (e[3] as AABB).expand(v[i])
		for k in range(1, poly.size() - 1):
			area += (v[poly[k]] - v[poly[0]]).cross(v[poly[k + 1]] - v[poly[0]]).length() * 0.5
		e[0] += area
		if area > e[2]:
			e[2] = area
			e[1] = c
	var bad := 0
	for e: Array in isles.values():
		if e[0] < 0.6:
			continue
		var out: bool = (e[1] as Vector3).z < -62.0 and (e[1] as Vector3).y > 44.0
		var off := WorldNav.gap(map, e[1], ROPE if out else HOME, 7)
		if off > 1.5:
			bad += 1
			var b: AABB = e[3]
			print("STUCK %5.1f m2 at %s  x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f  ends %.1f m short" % [e[0], (e[1] as Vector3).snapped(Vector3.ONE * 0.1), b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z, off])
	print("STUCK patches: %d of %d" % [bad, isles.size()])
	quit()
