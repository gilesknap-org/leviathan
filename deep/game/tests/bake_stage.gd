extends Node

func bake(path: String) -> int:
	var packed: PackedScene = load(path)
	if not packed:
		return 1
	var edited := packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	# Bake inside a running copy, so geometry built by scripts counts too.
	Settings.volatile = true
	var live := packed.instantiate()
	for region: NavigationRegion3D in live.find_children("*", "NavigationRegion3D", true, false):
		if region.navigation_mesh:
			region.navigation_mesh.clear()
	add_child(live)
	for i in 6:
		await get_tree().physics_frame
	var n := 0
	for region: NavigationRegion3D in live.find_children("*", "NavigationRegion3D", true, false):
		var where := live.get_path_to(region)
		var twin := edited.get_node_or_null(where) as NavigationRegion3D
		print("%s: %d polygons" % [where, region.navigation_mesh.get_polygon_count()])
		if not twin:
			print("  made by a script; left to bake at load")
			continue
		var file := "%s/nav_%d.res" % [path.get_base_dir(), n]
		ResourceSaver.save(region.navigation_mesh, file)
		twin.navigation_mesh = load(file)
		n += 1
	if n:
		var out := PackedScene.new()
		out.pack(edited)
		ResourceSaver.save(out, path)
	edited.free()
	live.queue_free()
	for i in 4:
		await get_tree().process_frame
	return 0
