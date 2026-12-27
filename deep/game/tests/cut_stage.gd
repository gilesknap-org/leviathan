extends Node

var _clock := -1.0
var _heard: Array[String] = []

func film(args: PackedStringArray) -> void:
	var opt := {out = "/tmp/cut", frames = "8", level = "", kit = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var id := StringName(opt.id)
	# moss=1: with the other player's mark filled
	Staging.stand_in = int(opt.get("moss", "-1"))
	Settings.volatile = true
	# quality=0: quick pictures, for where things are and not for the light
	if opt.has("quality"):
		Settings.put(&"quality", int(opt.quality))
	# A controller that goes to sleep in the room would bring up the pause menu
	if Input.joy_connection_changed.is_connected(Settings._on_pad):
		Input.joy_connection_changed.disconnect(Settings._on_pad)
	SaveFile.path = "user://cut_%s.json" % id
	SaveFile.erase()
	for flag: String in String(opt.get("flags", "")).split(",", false):
		Game.flags[flag] = true
	# The chapter's own opening would run first; this tool starts scenes itself.
	Game.level_id = StringName(opt.level)
	var packed: PackedScene = load("res://levels/%s/%s.tscn" % [opt.level, opt.level])
	var level := packed.instantiate() as Level
	var opening := level.intro_cutscene
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	for i in 30:
		await get_tree().physics_frame
	var player := level.player
	if opt.has("before"):
		# before=lift.go(2): something the level has done by then
		var first := Expression.new()
		first.parse(opt.before)
		first.execute([], level)
	if opt.has("place"):
		var p: PackedStringArray = opt.place.split(",")
		player.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if p.size() > 3:
			player.view.set_facing(deg_to_rad(float(p[3])))
		player.reset_physics_interpolation()
		for i in 30:
			await get_tree().physics_frame
	print("CUT %s (chapter opens with %s)" % [id, opening])
	var lines: Array = Story.script_data.cutscenes.get(String(id), [])
	var total := 1.0
	for l: Dictionary in lines:
		total += float(l.get("wait", 0.4)) + Story.voice_length(StringName(l.id), l.text) + 0.15
	var times: Array[float] = []
	if opt.has("at"):
		for t: String in opt.at.split(","):
			times.append(float(t))
	else:
		for i in int(opt.frames):
			times.append(total * (i + 0.5) / int(opt.frames))
	Story.line_started.connect(func(line: StringName) -> void: print("  %6.2f  line %s (%.1f s)" % [_clock, line, Story.voice_length(line, "")]))
	var ended := [false]
	var before := [player.global_position, Game.flags.duplicate()]
	_clock = 0.0
	if opt.has("call"):
		# call=_power, or call=_finale/reveal for something the level holds
		var owner_: Object = level.get(opt.call.get_slice("/", 0)) if "/" in opt.call else level
		var method := StringName(opt.call.get_slice("/", opt.call.get_slice_count("/") - 1))
		if "_player" in owner_ and not owner_._player:
			owner_._player = player
		var blanks := []
		blanks.resize(owner_.get_method_argument_count(method))
		owner_.callv(method, blanks)
	else:
		Story.cutscene(id)
	Story.cutscene_finished.connect(func(_i: StringName) -> void: ended[0] = true)
	var shot := 0
	var seen := ""
	var cost := {}
	var port := get_viewport().get_viewport_rid()
	if opt.has("cost"):
		Quality.set_tier(int(opt.get("tier", "2")), get_tree())
		Settings.put(&"scale", 1.0)
		RenderingServer.viewport_set_measure_render_time(port, true)
	var whole := opt.has("film") or opt.has("cost")
	# film=5: five pictures a second as files, for a computer without a graphics card
	var rate := float(opt.get("film", "0"))
	var due := 0.0
	var count := 0
	var probe: Node
	# A level may take a moment before its scene begins
	for i in 400:
		if Story.in_cutscene:
			break
		await get_tree().process_frame
	_clock = 0.0
	if opt.has("probe"):
		probe = load("res://tests/cut_probe.gd").new()
		add_child(probe)
		for node: Cutscene in get_tree().get_nodes_in_group(&"cutscene"):
			if node.id == id and node.playing():
				probe.scene = node
	print("FILM begins at frame %d" % Engine.get_frames_drawn())
	while not ended[0] and _clock < 300.0:
		await get_tree().process_frame
		_clock += get_process_delta_time()
		if opt.has("skip") and _clock >= float(opt.skip):
			Input.action_press(&"interact")
		seen = _watch(id, seen)
		if probe:
			probe.look(_clock, get_process_delta_time())
		if opt.has("cost"):
			var part := " ".join(seen.split(" ").slice(0, 2))
			cost.get_or_add(part, []).append(RenderingServer.viewport_get_measured_render_time_gpu(port))
		if whole and rate > 1.0:
			if RenderingServer.render_loop_enabled and _clock >= due:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s_%04d.jpg" % [opt.out, count], 0.88)
				count += 1
				due = count / rate
			RenderingServer.render_loop_enabled = due - _clock < 0.05
		if whole:
			continue
		# Nothing is drawn except in the second before a picture: light and mist need that to settle.
		RenderingServer.render_loop_enabled = shot < times.size() and times[shot] - _clock < 0.7
		if shot < times.size() and _clock >= times[shot]:
			await _snap(opt.out, shot)
			shot += 1
	Input.action_release(&"interact")
	for part: String in cost:
		# The first few belong to the shot before
		var times_: Array = cost[part].slice(4)
		if times_:
			var worst: float = times_.max()
			var when := times_.find(worst)
			times_.sort()
			print("COST %s %s %s: median %.1f ms, 95 of 100 under %.1f, worst %.1f in picture %d of %d" % [id, get_tree().root.size, part, times_[times_.size() / 2], times_[int(times_.size() * 0.95)], worst, when, times_.size()])
	if probe:
		probe.tell()
	RenderingServer.render_loop_enabled = true
	print("  %6.2f  handed back at %s, facing %.0f, controlled %s, weapon %s; was at %s" % [_clock, player.global_position.snapped(Vector3.ONE * 0.1),
		rad_to_deg(player.view.yaw), player.controlled, Game.loadout.current, (before[0] as Vector3).snapped(Vector3.ONE * 0.1)])
	print("  flags set: %s" % [Game.flags.keys().filter(func(f: Variant) -> bool: return Game.flags[f] != before[1].get(f))])
	for i in 45:
		await get_tree().process_frame
	print("FILM ends at frame %d" % Engine.get_frames_drawn())
	if not whole:
		await _snap(opt.out, shot)

func _snap(out: String, shot: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [out, shot])
	print("  %6.2f  FRAME %d" % [_clock, shot])

func _watch(id: StringName, seen: String) -> String:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return seen
	var from := camera.global_position
	var state := ""
	for scene: Cutscene in get_tree().get_nodes_in_group(&"cutscene"):
		if scene.id == id and scene.playing():
			state = scene.shot_name()
	var trouble: Array[String] = []
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = from
	query.collision_mask = Layers.WORLD
	var space := camera.get_world_3d().direct_space_state
	if state and space.intersect_shape(query, 1):
		trouble.append("camera touches something solid")
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		var at := e.global_position + Vector3.UP
		if state and e.visible and at.distance_to(from) < 60.0 and camera.is_position_in_frustum(at) \
				and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, Layers.WORLD)):
			trouble.append("%s in view" % e.id)
	var now := "%s %s" % [state if state else "player's own view", ", ".join(trouble)]
	if now != seen:
		print("  %6.2f  shot %s at %s" % [_clock, now, from.snapped(Vector3.ONE * 0.1)])
	return now
