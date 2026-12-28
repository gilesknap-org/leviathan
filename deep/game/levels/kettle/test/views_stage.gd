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
	if "marks" in opt.only:
		Game.flags["measured_marlow"] = true
		Game.flags["measured_moss"] = true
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
	player.view.lamp_on = opt.lamp != "0"
	var other: CoopSuit = null
	if opt.lamp == "2":
		other = CoopSuit.body(1)
		level.add_child(other.model())
		other.model().hide()
		other.lamp.reparent(level)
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
		if other:
			# Moss stands to the left and looks at the same place
			var eyes := feet + Vector3(0, 1.69, 0) + way.cross(Vector3.UP).normalized() * -0.55
			other.lamp.look_at_from_position(eyes, views[id][1])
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
		if opt.has("tries"):
			await _charts(level, player, opt.out, id)
			continue
		await RenderingServer.frame_post_draw
		var path := "%s/visit%s_%s%s.png" % [opt.out, opt.visit, id, {"0": "_no_lamp", "2": "_two_lamps"}.get(opt.lamp, "")]
		get_tree().root.get_texture().get_image().save_png(path)
		print("VIEW ", path)

## What burns Kit's charts out: each light taken away in turn, and then paper that throws back less. TRY says how much of
## the sheets is burnt out (brighter than 0.93 of white), and how bright they are in the middle.
func _charts(level: Level, player: Player, out: String, id: String) -> void:
	var charts := level.find_children("*", "ChartsPuzzle", true, false)[0] as ChartsPuzzle
	var lamp: Pendant
	for p: Pendant in level.find_children("*", "Pendant", true, false):
		if p.global_position.distance_to(Vector3(12.5, 2.78, 3.1)) < 0.6:
			lamp = p
	var lantern := charts.find_child("YellowLamp", true, false) as Node3D
	var over := lamp.base_energy
	var high := lamp.position
	var under := charts._lamp_under.emission_energy_multiplier
	# name, paper, player's lamp, lamp over the table, light in and round the board, lantern, solved
	var tries := [["1_was", 1.0, true, over, true, true, false], ["2_was_no_player", 1.0, false, over, true, true, false], ["3_was_no_lamp", 1.0, true, 0.0, true, true, false],
		["4_was_no_board", 1.0, true, over, false, true, false], ["5_was_no_lantern", 1.0, true, over, true, false, false], ["6_was_lamp_low", 1.0, true, over, true, true, false],
		["7_paper_75", 0.75, true, over, true, true, false], ["8_paper_60", 0.6, true, over, true, true, false], ["9_paper_45", 0.45, true, over, true, true, false],
		["a_paper_60_no_player", 0.6, false, over, true, true, false], ["b_paper_60_solved", 0.6, true, over, true, true, true], ["c_paper_45_solved", 0.45, true, over, true, true, true]]
	for row: Array in tries:
		var paper := Color(row[1], row[1], row[1])
		for sheet: MeshInstance3D in charts._board.find_children("*", "MeshInstance3D", true, false):
			var m := sheet.material_override as StandardMaterial3D
			if m and sheet.get_parent().name.begins_with("Sheet_"):
				m.albedo_color = paper
		charts._lamp_under.albedo_color = Color("d8cfb8") * paper
		player.view.lamp_on = row[2]
		lamp.base_energy = row[3]
		lamp.position.y = high.y - (0.43 if row[0] == "6_was_lamp_low" else 0.0)		# where it hung before
		charts._lamp_under.emission_energy_multiplier = (0.5 if row[6] else under) if row[4] else 0.0
		charts._glow.base_energy = (0.7 if row[6] else 0.4) if row[4] else 0.0
		lantern.visible = row[5]
		for i in 70:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := get_tree().root.get_texture().get_image()
		picture.save_png("%s/charts_%s_%s.png" % [out, id, row[0]])
		var burnt := 0
		var all := 0
		var bright: Array[float] = []
		for i in 60:
			for k in 40:
				var spot := charts._board.to_global(ChartsPuzzle.MIDDLE + Vector3((i / 59.0 - 0.5) * 1.25, (k / 39.0 - 0.5) * 0.85, 0.01))
				var at := Vector2i(level.get_viewport().get_camera_3d().unproject_position(spot))
				if not Rect2i(Vector2i.ZERO, picture.get_size()).has_point(at):
					continue
				var lum := picture.get_pixelv(at).get_luminance()
				bright.append(lum)
				all += 1
				burnt += int(lum > 0.93)
		bright.sort()
		print("TRY %-6s %-22s burnt %3d %%  middle %.2f  darkest tenth %.2f" % [id, row[0], 100 * burnt / maxi(all, 1), bright[all / 2], bright[all / 10]])
