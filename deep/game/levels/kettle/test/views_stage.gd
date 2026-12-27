extends Node

func take(args: PackedStringArray, views: Dictionary) -> void:
	var opt := {out = "", visit = "1", only = "", lamp = "1", quality = "2"}
	for a in args:
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.volatile = true
	Settings.put(&"quality", int(opt.quality))
	SaveFile.path = "user://kettle_views_%s.json" % opt.visit
	SaveFile.erase()
	Game.level_id = &"kettle"
	Game.flags["kettle_scratch"] = true		# nothing along the pipes meanwhile
	if opt.visit == "3":
		Game.flags["saved_dobbs"] = true
		Game.flags["saved_anselm"] = true
	var level: Level = (load("res://levels/kettle/kettle.tscn") as PackedScene).instantiate()
	level.set("chatter_stage", StringName("k" + opt.visit))
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	while not level.get("settled"):
		await get_tree().process_frame
	# Every dot of the picture, whatever Automatic would choose
	Settings.put(&"resolution", 1.0)
	var player := level.player
	player.set_control(false)
	player.view.hands.hide()
	player.view.lamp_on = opt.lamp == "1"
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var screen := get_tree().root.get_viewport_rid()
	if opt.has("cost"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		print("COST at %s on %s" % [get_tree().root.size, RenderingServer.get_video_adapter_name()])
	for id: String in views:
		if opt.only and id not in opt.only.split(","):
			continue
		var feet: Vector3 = views[id][0]
		var way: Vector3 = views[id][1] - feet - Vector3.UP * PlayerMotor.EYE
		var lower: float = PlayerMotor.EYE - views[id][2] if views[id].size() > 2 else 0.0
		(level.find_child("FrontDoor", true, false) as Door).load_state(id != "shut")
		player.global_position = feet + Vector3.UP * 0.02
		player.reset_physics_interpolation()
		player.view.set_facing(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		# Lamps share out their shadows, and bounced light needs a while to settle
		for i in 150:
			await get_tree().process_frame
		if lower:
			# Moss's eyes: the same look from further down
			var eye := Camera3D.new()
			level.add_child(eye)
			eye.fov = player.view.camera.fov
			eye.global_transform = player.view.camera.global_transform.translated(Vector3.DOWN * lower)
			eye.make_current()
			for i in 60:
				await get_tree().process_frame
		else:
			player.view.camera.make_current()
		if opt.has("cost"):
			RenderingServer.viewport_set_measure_render_time(screen, true)
			var times: Array[float] = []
			# Without showing them: a hidden display is so slow that the card would go to sleep
			for i in 120:
				RenderingServer.force_draw(false, 0.011)
				if i >= 60:
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
			times.sort()
			print("COST %-8s %6.2f ms" % [id, times[30]])
			continue
		await RenderingServer.frame_post_draw
		var path := "%s/visit%s_%s%s.png" % [opt.out, opt.visit, id, "" if opt.lamp == "1" else "_no_lamp"]
		get_tree().root.get_texture().get_image().save_png(path)
		print("VIEW ", path)
