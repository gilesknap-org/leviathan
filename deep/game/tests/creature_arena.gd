extends "res://tests/creature_film_stage.gd"
# Run with creature_film.gd -- <folder> arena. Compare the largest final wave,
# including co-op additions and the two possible survivors. Then release the AI.
# Same fixture on main. No references to new classes from the harness.

var crowd: Array[Enemy] = []
var probes: Array[Probe] = []
var room: Level
var port: RID
var fight: EncounterZone
var roster: Array[StringName]
var setting := "studio"
var focus := Vector3(0, 0, 1)
var forward := Vector3.FORWARD
var eye := Vector3(0, 1.58, 8)

func run() -> void:
	await get_tree().process_frame
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var prefs := get_tree().root.get_node("Settings")
	prefs.volatile = true
	prefs.put(&"quality", 2)
	prefs.put(&"resolution", 1.0)
	prefs.put(&"vsync", false)
	RenderingServer.render_loop_enabled = false
	seed(127)
	room = load("res://levels/l4_fever/l4_fever.tscn").instantiate()
	fight = room.get_node("Play/Hold")
	var wave := EncounterZone.parse(fight.waves[-1])
	roster = CoopScaling.wave(wave, fight)
	var last := EncounterZone.parse(fight.waves[-2])
	roster.append_array(last.slice(0, fight.next_when_left))
	print("CROWD ", wave, " expanded ", roster)
	# Cinema blocking for the repeatable comparisons. Keep small bodies in
	# front and the two survivors behind the main group. Foot rays stay live.
	roster.sort_custom(func(a: StringName, b: StringName) -> bool: return a == &"skitter" and b != a)
	kind = "bench"
	port = get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	await _take()
	crowd.clear()
	probes.clear()
	setting = "room"
	# The hall has no floor in the middle. Keep the entire sweep on the
	# southeast side, including the back row at the start of the 6 m take.
	eye = Vector3(11, 1.58, 22)
	focus = eye + forward * 7.0 - Vector3.UP * eye.y
	seed(127)
	room.intro_cutscene = &""
	get_tree().root.add_child(room)
	Quality.set_tier(Quality.HIGH, get_tree())
	room.player.invulnerable = true
	room.player.global_position = eye - Vector3.UP * 1.48
	room.player.reset_physics_interpolation()
	room.hud.visible = false
	room.player.view.lamp_on = false
	# Set dress and lights for the actual encounter without triggering random arrivals.
	fight.trigger = EncounterZone.Trigger.MANUAL
	room.get_node("Play/Welcome").trigger = EncounterZone.Trigger.MANUAL
	for flag in [&"l4_garden", &"l4_nursery", &"l4_canal", &"l4_lamps"]:
		Game.set_flag(flag)
	stage = Node3D.new()
	get_tree().root.add_child(stage)
	camera = Camera3D.new()
	camera.fov = 74.0
	stage.add_child(camera)
	var lamp := room.player.view.lamp.duplicate() as SpotLight3D
	camera.add_child(lamp)
	lamp.visible = true
	camera.make_current()
	camera.look_at_from_position(eye, focus + Vector3.UP * 0.83)
	for i in 72:
		await get_tree().physics_frame
		RenderingServer.force_draw(false, 1.0 / 60)
	port = get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	print("ARENA ", get_tree().root.size, " scale ", get_tree().root.scaling_3d_scale, " tier ", Quality.tier, " ", RenderingServer.get_video_adapter_name())
	print("EYE ", eye, " player ", room.player.global_position)
	for id in roster:
		_add_subject(id)
	for distance: float in [6.0, 2.5]:
		await _sample(distance, false)
	for e in crowd:
		e.set_physics_process(true)
		e.agent.avoidance_enabled = true
		e.told(room.player.global_position, 0.0)
	await _sample(2.5, true)
	room.queue_free()
	stage.queue_free()
	await get_tree().process_frame

func _bench() -> void:
	camera.fov = 74.0
	camera.look_at_from_position(eye, focus + Vector3.UP * 0.83)
	for id in roster:
		_add_subject(id)
	for distance: float in [6.0, 2.5]:
		await _sample(distance, false)

func _add_subject(id: StringName) -> void:
	var e := _make(id)
	crowd.append(e)
	var start := Probe.new()
	var end := Probe.new()
	end.start = start
	var sk := e.model.skeleton
	sk.add_child(start)
	sk.move_child(start, 0)
	sk.add_child(end)
	probes.append(end)

func _position(distance: float, tick: int) -> void:
	for i in crowd.size():
		var e := crowd[i]
		var row := i / 5
		var column := i % 5 - 2
		var gap := distance + 1.72 * row - tick * 0.004
		var x := column * minf(1.95, 0.43 * gap) + (0.39 if row == 1 else 0.0)
		var p := eye + forward * gap + Vector3.RIGHT * x
		e.position = Vector3(p.x, 0.0, p.z)
		e.rotation.y = PI + atan2(-x, gap)
		e.model.move(0.7, 1.0 / 60)

func _sample(distance: float, live: bool) -> void:
	var label := "live" if live else "%s_%s" % [setting, distance]
	var gpu := PackedFloat32Array()
	var cpu := PackedFloat32Array()
	var elapsed := PackedFloat32Array()
	var update := PackedFloat32Array()
	var active := 0
	var clear := 0
	var begin := Time.get_ticks_usec()
	var offsets := PackedInt32Array()
	for tick in 240:
		await get_tree().physics_frame
		if not live:
			_position(distance, tick - 120)
			if tick == 4 and distance == 6.0:
				for e in crowd:
					var box := e.model.hitboxes[0]
					var hit := Hit.make(2.0, &"rivet", null, box.global_position, forward)
					hit.part = box.part
					e.damaged.emit(hit)
		if tick >= 60:
			# Elapsed outside force_draw, including physics, pose and scene updates.
			update.append((Time.get_ticks_usec() - begin) / 1000.0)
		if tick == 60:
			RenderingServer.viewport_set_measure_render_time(port, true)
			for probe in probes:
				offsets.append(probe.samples.size())
		RenderingServer.force_draw(false, 1.0 / 60)
		var now := Time.get_ticks_usec()
		if tick >= 60:
			elapsed.append((now - begin) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(port) + RenderingServer.get_frame_setup_time_cpu())
		begin = now
	# Skeleton modifiers finish after the physics signal for the final tick.
	await get_tree().physics_frame
	for e in crowd:
		active += int(camera.is_position_in_frustum(e.aim_point()))
		var ray := PhysicsRayQueryParameters3D.create(eye, e.aim_point(), Layers.WORLD)
		clear += int(e.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	var total := 0
	var frames := 0
	var scene := PackedInt32Array()
	scene.resize(180)
	for i in probes.size():
		var samples := probes[i].samples.slice(offsets[i])
		frames += samples.size()
		assert(samples.size() == scene.size(), "Incomplete pose sample")
		for tick in samples.size():
			total += samples[tick]
			scene[tick] += samples[tick]
	scene.sort()
	print("CROWD_US mean ", total / 180.0, " med ", scene[90], " p95 ", scene[171], " max ", scene[-1], " over ", 180 - scene.bsearch(400))
	print("SAMPLE ", label, " in frustum ", active, " clear of level geometry ", clear, " samples ", frames, " pose us per creature ", float(total) / maxi(1, frames))
	for times in [gpu, cpu, elapsed, update]:
		times.sort()
		print("MS median ", times[90], " p95 ", times[171], " max ", times[-1])
	print("RENDER draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " allocated MiB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)
	if not live:
		# The camera sweep spans the marked distance. Photograph its midpoint.
		_position(distance, 0)
		await get_tree().physics_frame
	await _shot(label)
