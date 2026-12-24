extends SceneTree
# Checks a built level: check_level.gd -- <level> <build dir>. Every mark with reach=True must be walkable to
# from the start (links count), with headroom; props must rest on something; the void must stay shut.

func _init() -> void:
	_run.call_deferred()

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := "res://levels/%s/" % args[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1] + "/level.json"))
	var problems: Array[String] = []
	var stage := Node3D.new()
	root.add_child(stage)
	for part: String in ["rock", "geo"]:
		stage.add_child((load(folder + part + ".scn") as PackedScene).instantiate())
	var region := NavigationRegion3D.new()
	region.navigation_mesh = load(folder + "nav.res")
	stage.add_child(region)
	# Only the links are wanted from the level itself
	var level: Node = (load(folder + args[0] + ".tscn") as PackedScene).instantiate()
	var links := level.get_node("Links")
	level.remove_child(links)
	links.owner = null
	stage.add_child(links)
	level.free()
	var map := region.get_navigation_map()
	NavigationServer3D.map_set_cell_size(map, 0.2)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	for i in 90:
		await physics_frame
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	region.navigation_mesh = region.navigation_mesh
	for i in 600:
		await physics_frame
		if i >= 90 and NavigationServer3D.map_get_iteration_id(map) > 0:
			break
	NavigationServer3D.map_force_update(map)

	var start := Vector3.ZERO
	for n: Dictionary in data.nodes:
		if n.type == "PlayerStart":
			start = _v(n.pos)
	# A big map can take longer than that to appear
	for i in 300:
		if not is_inf(_ends(map, start, start + Vector3(1, 0, -1))):
			break
		await physics_frame
	var reached := 0
	var stranded := 0
	for m: Dictionary in data.marks:
		if not m.reach or m.label == "start":
			continue
		var at := _v(m.pos)
		var there := _ends(map, start, at)
		if there > 1.3:
			problems.append("cannot walk to '%s' at %s (stops %.1f m short)" % [m.label, at, there])
			continue
		reached += 1
		if _ends(map, at, start) > 1.3 and not m.get("one_way", false):
			stranded += 1
	if stranded:
		print("note: no way back to the start on foot from %d of them" % stranded)
	var space := root.get_world_3d().direct_space_state
	var low := 99.0
	for p in region.navigation_mesh.get_polygon_count():
		var c := Vector3.ZERO
		var poly := region.navigation_mesh.get_polygon(p)
		for v in poly:
			c += region.navigation_mesh.get_vertices()[v]
		c /= poly.size()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 0.3, c + Vector3.UP * 6.0, 1))
		if hit:
			low = minf(low, hit.position.y - c.y)
	var floating := 0
	for batch: Dictionary in data.kit:
		var piece: String = batch.mesh
		if piece.begins_with("wall") or piece.begins_with("floor") or piece.begins_with("ceil") or data.get("hung", []).any(func(h: String) -> bool: return piece.begins_with(h)):
			continue
		for a: Array in batch.xf:
			var at := Vector3(a[3], a[7], a[11])
			# Thrown over on purpose
			if a[5] < 0.8:
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.12, at - Vector3.UP * 0.16, 1)):
				floating += 1
				problems.append("%s at %s rests on nothing" % [piece, at.snapped(Vector3.ONE * 0.1)])
	for leak: String in JSON.parse_string(FileAccess.get_file_as_string(args[1] + "/leaks.json")):
		problems.append(leak)
	for p in problems:
		print("PROBLEM ", p)
	print("CHECK %s: %d of %d marks reached, lowest headroom %.2f m, %d floating, %d problems" % [args[0], reached, data.marks.filter(func(m: Dictionary) -> bool: return m.reach and m.label != "start").size(), low, floating, problems.size()])
	quit(1 if problems else 0)

func _ends(map: RID, a: Vector3, b: Vector3) -> float:
	# map_get_path gives up after 4096 polygons, which a big cave exceeds
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	query.start_position = a
	query.target_position = b
	query.path_search_max_polygons = 0
	# Layer 2 is the crawls: open to the player, too low for enemies
	query.navigation_layers = 3
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	var path := result.path
	if path.is_empty():
		return INF
	var gap := path[-1] - b
	return Vector2(gap.x, gap.z).length() + maxf(0.0, absf(gap.y) - 1.0)
