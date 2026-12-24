extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/path.gd : how the navigation map would go from each step of the walk to the next.
# Prints corners, and marks where a link is used. Finds steps that can only be made by a long way round.

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var map := WorldNav.add(stage, load("res://levels/l5_engine/nav.res"))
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
	var steps: Array = load("res://levels/l5_engine/test/walk_stage.gd").STEPS
	var args := OS.get_cmdline_user_args()
	# Or through points of your own: x,y,z x,y,z ...
	var own: Array = Array(args).filter(func(a: String) -> bool: return a.count(",") == 2)
	if own:
		steps = own.map(func(a: String) -> Array: return [a, Vector3(a.get_slice(",", 0).to_float(), a.get_slice(",", 1).to_float(), a.get_slice(",", 2).to_float())])
	var last := Vector3(0, 24, 52)
	var name_ := "start"
	var verbose := "full" in args
	for step: Array in steps:
		var to: Vector3 = step[1]
		if to == Vector3.INF:
			continue
		var q := NavigationPathQueryParameters3D.new()
		q.map = map
		q.start_position = last
		q.target_position = to
		q.navigation_layers = 7
		q.path_search_max_polygons = 0
		q.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_ALL
		var r := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(q, r)
		var length := 0.0
		var line := ""
		for i in r.path.size():
			if i:
				length += r.path[i].distance_to(r.path[i - 1])
			var link := r.path_types[i] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK
			if link or verbose:
				line += "  %s%s" % ["*" if link else "", r.path[i].snapped(Vector3.ONE * 0.1)]
		print("PATH %s -> %s: %.0f m, straight %.0f, ends %.1f off%s" % [name_, step[0], length, last.distance_to(to), r.path[-1].distance_to(to) if r.path else INF, line])
		last = to
		name_ = step[0]
	quit()
