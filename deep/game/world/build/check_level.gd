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
	var nav: NavigationMesh = load(folder + "nav.res")
	var map := WorldNav.add(stage, nav)
	# Only the links are wanted from the level itself
	var level: Node = (load(folder + args[0] + ".tscn") as PackedScene).instantiate()
	var links := level.get_node("Links")
	level.remove_child(links)
	links.owner = null
	stage.add_child(links)
	level.free()
	await WorldNav.ready(map, nav, self)

	var start := Vector3.ZERO
	for n: Dictionary in data.nodes:
		if n.type == "PlayerStart":
			start = _v(n.pos)
	# A big map can take longer than that to appear
	for i in 300:
		if not is_inf(WorldNav.gap(map, start, start + Vector3(1, 0, -1))):
			break
		await physics_frame
	var reached := 0
	var stranded := 0
	for m: Dictionary in data.marks:
		if not m.reach or m.label == "start":
			continue
		var at := _v(m.pos)
		var there := WorldNav.gap(map, start, at)
		if there > 1.3:
			problems.append("cannot walk to '%s' at %s (stops %.1f m short)" % [m.label, at, there])
			continue
		# An enemy that cannot come out leaves a fight nobody can win
		if m.kind == "spawn" and WorldNav.gap(map, start, at, 1) > 1.3:
			problems.append("an enemy could not leave the spawn at %s without crawling" % at)
		reached += 1
		if WorldNav.gap(map, at, start) > 1.3 and not m.get("one_way", false):
			stranded += 1
	if stranded:
		print("note: no way back to the start on foot from %d of them" % stranded)
	# Drops an enemy can take but not come back from. The builder keeps enemies off the ones it finds; these are the layout's own
	for link: NavigationLink3D in links.get_children():
		if link.navigation_layers & 1 and not link.bidirectional and WorldNav.gap(map, link.position + link.end_position, link.position, 1) > 1.3:
			problems.append("an enemy that follows the link at %s is stranded; give it a way back or say enemies=False" % link.position.snapped(Vector3.ONE * 0.1))
	var space := root.get_world_3d().direct_space_state
	var low := 99.0
	for p in nav.get_polygon_count():
		var c := Vector3.ZERO
		var poly := nav.get_polygon(p)
		for v in poly:
			c += nav.get_vertices()[v]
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
