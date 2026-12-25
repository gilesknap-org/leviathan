extends Node

const BEATS := {island = 44.4, approach = 56.5, cable = 63.5, strike = 66.2, black = 66.74}

## On the clock of the second storyboard
func _course(t: float) -> Vector4:
	if t >= 56.5:
		var left := clampf((60.0 - t) / 3.5, 0.0, 1.0)
		return Vector4(-9.3, 0, 119.0 + 8.0 * left * (0.6 + 0.4 * left), 0.0)
	return Vector4(40.0, 0, 430.0 - 4.2 * (t - 7.0), deg_to_rad(-5.0 * smoothstep(27.0, 41.0, t) + 9.0 * smoothstep(50.5, 56.0, t)))

## The four shots from outside as the board has them: [starts, ends, from, to (level course, or the scene), what it looks at, lens]
const SHOTS := {A = [0.0, 7.0, Vector3(7, 1.6, -33), Vector3(5.5, 3.0, -0.5), 37.0], B = [30.5, 34.0, Vector3(10, 2.6, 14), Vector3(9, 3.3, 11), 32.0],
	C = [41.8, 47.0, Vector3(6, 10, 29), Vector3(6, 18, 34), 40.0], D = [56.5, 60.0, Vector3(-15.4, 3.95, 111.0), Vector3(-14.4, 3.95, 111.6), 28.0]}

func _shot(which: String, sea: LandingSea, t: float, c: Vector4, cam: Camera3D) -> void:
	var s: Array = SHOTS[which]
	var k := clampf((t - s[0]) / (s[1] - s[0]), 0.0, 1.0)
	var p := (s[2] as Vector3).lerp(s[3], k)
	cam.fov = s[4]
	if which == "D":
		cam.transform = Transform3D(Basis.IDENTITY, p).looking_at(Vector3(-11.0, 3.6, 124.0))
		return
	var at := Vector3(c.x + p.x, p.y, c.z + p.z)
	if which != "C":
		var top := -99.0
		for i in 9:
			top = maxf(top, sea.height(at.x + (i % 3 - 1) * 1.2, at.z + (i / 3 - 1) * 1.2, t))
		at.y = maxf(at.y, top + 0.95)
	var her := Vector3(c.x, 0, c.z)
	match which:
		"A": cam.transform = Transform3D(Basis.IDENTITY, at).looking_at((her + Vector3(0.5, 2.6, -4)).lerp(her + Vector3(0.6, 3.0, -1.4), k))
		"B": cam.transform = Transform3D(Basis.IDENTITY, at).looking_at(her + Vector3(0.5, 3.0, -4))
		"C": cam.transform = Transform3D(Basis.IDENTITY, at).looking_at(Vector3(14.0, 6.0, 0.0))

## The long take, `s` seconds from its first picture
func _fly(take: RefCounted, _sea_: LandingSea, s: float, c: Vector4, cam: Camera3D) -> void:
	var now: Array = take.call("at", s)
	var way := ((now[1] as Vector3) - (now[0] as Vector3)).normalized().slerp((take.get("ISLAND") as Vector3).normalized(), now[2])
	cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.z) + (now[0] as Vector3)).looking_at(Vector3(c.x, 0, c.z) + (now[0] as Vector3) + way)
	cam.fov = now[3]

func _look(sea: LandingSea, t: float, boat: Node3D, off: Vector3, to: Vector3) -> Transform3D:
	var from := Vector3(boat.position.x + off.x, 0, boat.position.z + off.z)
	# Above the highest water within an arm's length, so that no crest closes over the lens
	var top := -99.0
	for i in 9:
		top = maxf(top, sea.height(from.x + (i % 3 - 1) * 1.2, from.z + (i / 3 - 1) * 1.2, t))
	from.y = top + off.y
	return Transform3D(Basis.IDENTITY, from).looking_at(boat.position + to)

## The long take ends where the first storyboard's clock begins
const TAKE := LandingOutside.HEAD - 7.0

func film() -> void:
	var opt := {out = "/tmp", at = "2", view = "seat", fov = "60", bench = "", tier = "2", take = "res://cutscenes/landing/outside_take.gd"}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var root := get_tree().root
	Settings.volatile = true
	Quality.set_tier(int(opt.tier), get_tree())
	Settings.put(&"scale", 1.0)
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = Vector3(0, 0, -3000)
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
	var beats := BEATS.duplicate()
	if "T:" in String(opt.at):
		beats.outside = -TAKE
	sea.build(stage, beats)
	storm.build(stage, boat, beats)
	island.build(stage, beats)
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
		times.append(float(s.get_slice(":", s.get_slice_count(":") - 1)) - (TAKE if s.begins_with("T:") else 0.0))
		views.append(s.get_slice(":", 0) if ":" in s else String(opt.view))
	var take: RefCounted = load(opt.take).new() if "T" in views else null
	var step := func(t: float) -> void:
		var c := _course(t)
		boat.transform = sea.ride(c.x, c.z, c.w, t)
		storm.outside(opt.view != "seat")
		if opt.view == "T":
			_fly(take, sea, t + TAKE, c, cam)
		if SHOTS.has(opt.view):
			_shot(opt.view, sea, t, c, cam)
		match opt.view:
			"seat": cam.transform = boat.transform * Transform3D(Basis.IDENTITY, Vector3(0.55, 3.05, -1.98))
			"left": cam.transform = boat.transform * Transform3D(Basis(Vector3.UP, 1.1), Vector3(0.55, 3.05, -1.98))
			"roof": cam.transform = boat.transform * Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0.3, 4.9, -3.0))
			"out": cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x + 14, 4.0, c.z + 17)).looking_at(boat.position + Vector3(0, 2.0, -4))
			# From outside: low along her side, her quarter, behind and above, from the jetty. Low ones ride above the water
			"low": cam.transform = _look(sea, t, boat, Vector3(-11, 1.3, -9), Vector3(0, 2.0, -1.0))
			"bow": cam.transform = _look(sea, t, boat, Vector3(9, 1.0, -15), Vector3(0, 2.0, 0))
			"quarter": cam.transform = _look(sea, t, boat, Vector3(8, 3.0, 13), Vector3(-1.0, 2.4, -4))
			"over": cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x + 9, 24.0, c.z + 34)).looking_at(Vector3(c.x - 22, 12, c.z - 70))
			"high": cam.transform = Transform3D(Basis.IDENTITY, Vector3(c.x + 14, 38.0, c.z + 26)).looking_at(Vector3(-20, 16, 70))
			"jetty": cam.transform = Transform3D(Basis.IDENTITY, Vector3(-12.4, 5.6, 92)).looking_at(boat.position + Vector3(0, 1.6, 0))
			"swell": cam.transform = _look(sea, t, boat, Vector3(-26, 1.6, 14), Vector3(0, 3.0, -14))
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
		var from := maxf(t - 1.6, -TAKE if opt.view == "T" else 0.0)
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
		root.get_texture().get_image().save_jpg("%s/%s_%06.2f.jpg" % [opt.out, opt.view, t + (TAKE if opt.view == "T" else 0.0)], 0.93)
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
