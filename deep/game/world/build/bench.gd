extends SceneTree
# Frame times for every view of a level on each tier: bench.gd -- <level> <build dir> [tiers e.g. 0123]
# "2p" profiles tier 2 instead: what each effect costs, measured on and off in turn so that other load cancels out.

func _init() -> void:
	_run.call_deferred()

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1] + "/level.json"))
	var settings := root.get_node_or_null("Settings")
	if settings:
		settings.volatile = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var level: Node = (load("res://levels/%s/%s.tscn" % [args[0], args[0]]) as PackedScene).instantiate()
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	# Only then does the player have what the level gives them. By name: the game's own classes cannot be read yet when this script is
	if level.has_signal(&"began"):
		await Signal(level, &"began")
	else:
		await process_frame
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var view_rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view_rid, true)
	print("size ", root.size, "  adapter ", RenderingServer.get_video_adapter_name())
	if args.size() > 2 and args[2].ends_with("p"):
		await _profile(int(args[2]), data.views, cam, level, view_rid)
		quit()
		return
	for digit in (args[2] if args.size() > 2 and args[2] else "0123"):
		Quality.set_tier(int(digit), self)
		await _whole()
		var total := 0.0
		var worst := 0.0
		var count := 0
		for view: Dictionary in data.views:
			_look(cam, view, level)
			await _arrive(level)
			await _warm(90)
			var times: Array[float] = []
			var cpu := 0.0
			for i in 50:
				RenderingServer.force_draw(false, 0.011)
				times.append(RenderingServer.viewport_get_measured_render_time_gpu(view_rid))
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(view_rid) + RenderingServer.get_frame_setup_time_cpu()
			times.sort()
			var gpu := times[25]
			total += gpu
			worst = maxf(worst, gpu)
			count += 1
			print("BENCH tier %s  %-22s gpu %6.2f ms at %s MHz  cpu %5.2f ms  sees %4.0f m  draws %5d  tris %8d" % [digit, view.name, gpu, _clock(), cpu / 50.0, cam.far,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		print("BENCH tier %s  mean %.2f ms  worst %.2f ms  video memory %d MB" % [digit, total / count, worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	quit()

## As far as the player sees from there, or as the view itself says: lamps are sorted by depth in 32 steps of this length, so a longer sight
## costs more than the game does (1.6 ms in the Cisterns).
func _look(cam: Camera3D, view: Dictionary, level: Node) -> void:
	var player: Variant = level.get("player")
	cam.far = player.view.camera.far if player else 900.0
	var outdoors := level.find_child("Outdoors", true, false)
	if outdoors and outdoors.has_method(&"reach"):		# EngineOutdoors
		cam.far = outdoors.call(&"reach", _v(view.eye))
	cam.far = view.get("far", cam.far)
	cam.fov = 74.0
	cam.look_at_from_position(_v(view.eye), _v(view.target) + Vector3(0.001, 0, 0.001))

## Drawing without presenting: the hidden display presents so slowly that the card drops to idle clocks and every time looks four times too long.
func _warm(frames: int) -> void:
	await process_frame
	for i in frames:
		RenderingServer.force_draw(false, 0.011)

func _clock() -> String:
	var out := []
	OS.execute("nvidia-smi", ["--query-gpu=clocks.gr", "--format=csv,noheader,nounits"], out)
	return String(out[0]).strip_edges() if out else "?"

func _gpu(view_rid: RID, frames: int) -> float:
	await _warm(16)
	var times: Array[float] = []
	for i in frames:
		RenderingServer.force_draw(false, 0.011)
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(view_rid))
	times.sort()
	return times[frames / 2]

func _profile(tier: int, views: Array, cam: Camera3D, level: Node, view_rid: RID) -> void:
	Quality.set_tier(tier, self)
	await _whole()
	var env := (level.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var effects := ["sdfgi_enabled", "ssil_enabled", "ssao_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]
	print("viewport: msaa %d  screen aa %d  taa %s  scale %.2f  mode %d" % [root.msaa_3d, root.screen_space_aa, root.use_taa, root.scaling_3d_scale, root.scaling_3d_mode])
	for view: Dictionary in views:
		_look(cam, view, level)
		await _arrive(level)
		await _warm(90)
		var line := "PROFILE %-14s all %5.2f ms" % [view.name, await _gpu(view_rid, 30)]
		for key: String in effects:
			if env.get(key):
				var cost := 0.0
				for pass_ in 2:
					var on: float = await _gpu(view_rid, 20)
					env.set(key, false)
					cost += (on - await _gpu(view_rid, 20)) * 0.5
					env.set(key, true)
				line += "  %s %5.2f" % [key.trim_suffix("_enabled"), cost]
		var lamps := level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled)
		var on: float = await _gpu(view_rid, 20)
		for l: Light3D in lamps:
			l.shadow_enabled = false
		line += "  shadows(%d) %5.2f" % [lamps.size(), on - await _gpu(view_rid, 20)]
		for l: Light3D in lamps:
			l.shadow_enabled = true
		root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
		line += "  unshaded total %5.2f" % await _gpu(view_rid, 20)
		root.debug_draw = Viewport.DEBUG_DRAW_DISABLED
		print(line, "  at %s MHz" % _clock())

## The game's own frames between two views: the place's look has to fade in and the lamps to share out their shadows, or a room is timed with
## the moon of the last view still casting its shadows (Station Nine's canteen: 15.4 ms for 12.3).
func _arrive(level: Node) -> void:
	for fx: WorldFx in level.find_children("*", "WorldFx", true, false):
		fx._scan = 0.0
		for i in 200:
			await process_frame
			if i > 3 and fx._fade >= 1.0:
				break
			fx._fade_time = minf(fx._fade_time, 0.05)
		fx._share_shadows()
	await process_frame

## Every dot of the picture, whatever Automatic would choose
func _whole() -> void:
	var settings := root.get_node_or_null("Settings")
	if settings and "resolution" in settings.values:
		settings.put(&"resolution", 1.0)
		# Automatic, once off, stops the measuring too, and every time reads 0
		await process_frame
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
