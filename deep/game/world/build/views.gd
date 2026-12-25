extends SceneTree
# Renders the views named in a layout: views.gd -- <level> <build dir> [pattern] [k=v...]
# power=1 switches every circuit on first. tier=0..3 picks quality. frames=70.

func _init() -> void:
	_run.call_deferred()

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var opt := {}
	var pattern := ""
	for a in args.slice(2):
		for word in a.split(" ", false):
			if "=" in word:
				opt[word.get_slice("=", 0)] = word.get_slice("=", 1)
			else:
				pattern = word
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1] + "/level.json"))
	var settings := root.get_node_or_null("Settings")
	if settings:
		settings.volatile = true
	var level: Node = (load("res://levels/%s/%s.tscn" % [args[0], args[0]]) as PackedScene).instantiate()
	if level.has_meta(&"viewing") or "viewing" in level:
		level.set("viewing", true)
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	await process_frame
	Quality.set_tier(int(opt.get("tier", "2")), self)
	_whole()
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var cam := Camera3D.new()
	cam.far = 900.0
	root.add_child(cam)
	if opt.has("occ"):
		root.use_occlusion_culling = opt.occ == "1"
	if opt.has("power"):
		for lamp in root.find_children("*", "LightFixture", true, false):
			if lamp.group:
				WorldFx.current.set_power(lamp.group, true)
		WorldFx.current.swap_look("station", "station_lit", 0.01)
	var last := Vector3.INF
	for view: Dictionary in data.views:
		if pattern and not Array(pattern.split("|")).any(func(p: String) -> bool: return String(view.name).match("*" + p + "*")):
			continue
		cam.fov = view.fov
		var eye := _v(view.eye)
		var to := _v(view.target)
		cam.look_at_from_position(eye, to, Vector3.RIGHT if absf((to - eye).normalized().y) > 0.99 else Vector3.UP)
		cam.make_current()
		if WorldFx.current:
			WorldFx.current.time = 0.0
		for i in int(opt.get("frames", "70" if eye.distance_to(last) < 60.0 else "110")):
			await process_frame
		last = eye
		await RenderingServer.frame_post_draw
		var path: String = args[1] + "/views/" + view.name + opt.get("suffix", "") + ".png"
		root.get_texture().get_image().save_png(path)
		print("VIEW %-22s draws %5d  tris %8d" % [view.name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()

## Every dot of the picture, whatever Automatic would choose
func _whole() -> void:
	var settings := root.get_node_or_null("Settings")
	if settings and "resolution" in settings.values:
		settings.put(&"resolution", 1.0)
