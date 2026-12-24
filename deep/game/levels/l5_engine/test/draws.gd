extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/draws.gd -- x,y,z x,y,z : what the camera at the first point, looking at the second, has to draw. Surfaces by kind, and lamps with shadows.

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := Array(OS.get_cmdline_user_args()).map(func(s: String) -> Vector3: return Vector3(s.get_slice(",", 0).to_float(), s.get_slice(",", 1).to_float(), s.get_slice(",", 2).to_float()))
	var eye: Vector3 = a[0] if a else Vector3(0, 25.7, 47)
	var to: Vector3 = a[1] if a.size() > 1 else Vector3(0, 21, 0)
	var level: Node = (load("res://levels/l5_engine/l5_engine.tscn") as PackedScene).instantiate()
	level.set("viewing", true)
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	for i in 10:
		await process_frame
	var cam := Camera3D.new()
	cam.fov = 74.0
	cam.far = 900.0
	root.add_child(cam)
	cam.look_at_from_position(eye, to)
	cam.make_current()
	await process_frame
	var planes := cam.get_frustum()
	var sums := {}
	var lamps := 0
	for n: VisualInstance3D in level.find_children("*", "VisualInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		var box := n.global_transform * n.get_aabb()
		if planes.any(func(p: Plane) -> bool: return p.distance_to(box.get_support(-p.normal)) > 0.0):
			continue
		if n is Light3D:
			lamps += int((n as Light3D).shadow_enabled)
			continue
		var g := n as GeometryInstance3D
		if not g or (g.visibility_range_end > 0.0 and box.get_center().distance_to(eye) > g.visibility_range_end):
			continue
		var mesh: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else null)
		var id := String(n.name).rstrip("0123456789").trim_suffix("_")
		var row: Array = sums.get_or_add(id, [0, 0])
		row[0] += 1
		row[1] += mesh.get_surface_count() if mesh else 1
	var keys := sums.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return sums[x][1] > sums[y][1])
	var all := 0
	for k: String in keys:
		all += sums[k][1]
	print("DRAWS %d surfaces of %d kinds, %d lamps with shadows in view" % [all, keys.size(), lamps])
	for k: String in keys.slice(0, 45):
		print("DRAWS %5d in %4d  %s" % [sums[k][1], sums[k][0], k])
	quit()
