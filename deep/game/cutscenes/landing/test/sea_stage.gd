extends Node

const BEATS := {outside = 0.0, cabin = 0.0, file = 18.5, island = 36.0, approach = 43.7, cable = 56.5, strike = 59.2, black = 59.5}

func _course(t: float) -> Vector4:
	if t > 50.9:
		return Vector4(-9.3, 0, 119.0, 0.0)
	return Vector4(40.0, 0, 430.0 - 4.2 * t, deg_to_rad(-5.0) * smoothstep(20.0, 34.0, t) * (1.0 - smoothstep(43.5, 47.0, t)))

func film() -> void:
	var opt := {out = "/tmp", at = "2", view = "seat", fov = "60", bench = "", tier = "2"}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var root := get_tree().root
	Settings.volatile = true
	Quality.set_tier(int(opt.tier), get_tree())
	Settings.put(&"scale", 1.0)
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = Vector3(0, 0, 3000)
	var boat: Node3D = load("res://models/setpieces/nellie.glb").instantiate()
	(boat.find_child("searchlight_beam", true, false) as Node3D).hide()
	stage.add_child(boat)
	var world := WorldEnvironment.new()
	world.environment = WorldLook.make("storm")
	root.add_child(world)
	await get_tree().process_frame
	var sea := LandingSea.new()
	var storm := LandingStorm.new()
	var island := LandingIsland.new()
	for part: Node3D in [sea, storm, island]:
		stage.add_child(part)
	sea.build(stage, BEATS)
	storm.build(stage, boat, BEATS)
	island.build(stage, BEATS)
	world.environment = storm.environment
	storm.environment.ambient_light_energy = 0.35
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("ffb066")
	bulb.light_energy = 0.15
	bulb.omni_range = 3.2
	bulb.position = Vector3(0, 3.42, -1.85)
	boat.add_child(bulb)
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.05
	cam.fov = float(opt.fov)
	stage.add_child(cam)
	cam.make_current()
	# at=2,roof:20 : a moment may name its own view
	var times: Array = []
	var views: Array[String] = []
	for s in String(opt.at).split(","):
		times.append(float(s.get_slice(":", s.get_slice_count(":") - 1)))
		views.append(s.get_slice(":", 0) if ":" in s else String(opt.view))
	var step := func(t: float) -> void:
		var c := _course(t)
		boat.transform = sea.ride(c.x, c.z, c.w, t)
		match opt.view:
			"seat": cam.transform = boat.transform * Transform3D(Basis.IDENTITY, Vector3(0.55, 3.05, -1.98))
			"left": cam.transform = boat.transform * Transform3D(Basis(Vector3.UP, 1.1), Vector3(0.55, 3.05, -1.98))
			"roof": cam.transform = boat.transform * Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0.3, 4.9, -3.0))
			"out": cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x + 14, 4.0, c.z + 17)).looking_at(boat.position + Vector3(0, 2.0, -4))
			"day": cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x + 10, 9.0, c.z + 20)).looking_at(boat.position + Vector3(0, 0, -30))
		sea.at(t, boat.transform)
		storm.at(t, boat.transform)
		island.at(t, cam.position)
	if opt.bench:
		await _bench(times, step, storm, island, sea)
		return
	var n := 0
	for t: float in times:
		opt.view = views[n]
		var from := maxf(t - 2.0, 0.0)
		RenderingServer.render_loop_enabled = false
		while from < t:
			step.call(from)
			if t - from < 0.35:
				RenderingServer.render_loop_enabled = true
			await get_tree().process_frame
			from += 1.0 / 30.0
		step.call(t)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%06.2f.jpg" % [opt.out, opt.view, t], 0.93)
		n += 1
		print("SHOT %.1f slam %.2f boat %s" % [t, sea.slam(t), boat.transform.origin.snapped(Vector3.ONE * 0.1)])

func _bench(times: Array, step: Callable, storm: Node3D, island: Node3D, sea: Node3D) -> void:
	var root := get_tree().root
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("size ", root.size, " ", RenderingServer.get_video_adapter_name())
	var sets: Array[Array] = [[], [sea], [storm], [island], [sea, storm, island]]
	for t: float in times:
		var best: Array[float] = [99.0, 99.0, 99.0, 99.0, 99.0]
		step.call(t)
		# The card changes its clocks as it likes, so every set is measured several times in turn and its best kept
		for turn in 6:
			for n in sets.size():
				for part: Node3D in [sea, storm, island]:
					part.visible = not sets[n].has(part)
				await get_tree().process_frame
				var got: Array[float] = []
				# Drawn and not shown: a hidden display shows so slowly that the card goes to sleep and every time comes out too long
				for i in 24:
					RenderingServer.force_draw(false, 0.011)
					if i > 8:
						got.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
				got.sort()
				best[n] = minf(best[n], got[got.size() / 2])
		print("RES t %5.1f  all %.2f  without sea %.2f  without storm %.2f  without island %.2f  without all three %.2f" % ([t] + best))
