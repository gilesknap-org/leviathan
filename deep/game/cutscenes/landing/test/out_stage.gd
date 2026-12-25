extends Node

const BEATS := {outside = -LandingOutside.HEAD, cabin = 0.0, file = 18.5, island = 37.4, approach = 49.5, wave = 56.5, strike = 59.2, black = 59.74}
## From, to (metres, level with the boat), degrees.
const VIEWS := {
	bow = [Vector3(-7, 3.0, -19), Vector3(0, 2.4, -3), 38.0], beam = [Vector3(-17, 3.2, -2), Vector3(0, 2.6, -0.5), 48.0], star = [Vector3(15, 3.0, -9), Vector3(0, 2.6, -1), 46.0],
	quarter = [Vector3(-10, 4.4, 17), Vector3(0, 2.6, -1), 40.0], stern = [Vector3(1.5, 4.6, 18), Vector3(0, 2.4, 0), 36.0], glass = [Vector3(-1.6, 3.5, -9.4), Vector3(0.2, 3.0, -2.4), 32.0],
	port = [Vector3(-6.0, 3.3, -2.6), Vector3(0, 3.0, -2.2), 36.0], name = [Vector3(-7.5, 2.2, -9), Vector3(-1.2, 2.0, -5.6), 30.0], mast = [Vector3(-8, 6.5, 3), Vector3(0, 5.0, -1.4), 38.0],
	deck = [Vector3(-4.5, 5.2, 9), Vector3(0, 1.6, 3), 48.0], above = [Vector3(-16, 15, 26), Vector3(0, 1, -8), 40.0]}

const LATE := LandingOutside.HEAD

func film() -> void:
	var opt := {out = "/tmp", at = "2", view = "beam", fov = "", bench = "", tier = "2", from = "", to = "", warm = "2.0", space = "boat", film = "", go = "", rate = "30", part = "1/1", on = "0"}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var root := get_tree().root
	Settings.volatile = true
	Quality.set_tier(int(opt.tier), get_tree())
	Settings.put(&"scale", 1.0)
	var stage := Staging.new()
	stage.set_process(false)
	root.add_child(stage)
	stage.position = Vector3(0, 0, -3000)
	var world := WorldEnvironment.new()
	world.environment = WorldLook.make("storm")
	root.add_child(world)
	await get_tree().process_frame
	var sea := LandingSea.new()
	var storm := LandingStorm.new()
	var island := LandingIsland.new()
	var helm := LandingHelm.new()
	for part: Node3D in [sea, storm, island, helm]:
		stage.add_child(part)
	sea.build(stage, BEATS)
	island.build(stage, BEATS)
	helm.build(stage, BEATS, sea, storm)
	storm.build(stage, helm.boat, BEATS)
	var outside := LandingOutside.new()
	stage.add_child(outside)
	outside.build(helm, sea)
	world.environment = storm.environment
	storm.environment.ambient_light_energy = 0.5
	for part: Node in [sea, storm, island]:
		if part.has_method(&"outside"):
			part.call(&"outside", true)
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.15
	stage.add_child(cam)
	cam.make_current()
	var hood := ColorRect.new()
	hood.color = Color(0, 0, 0, 0)
	hood.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hood)
	var shots: Array = []
	for s in String(opt.at).split(","):
		for v in (String(opt.view).split(",") if not ":" in s else PackedStringArray([s.get_slice(":", 1)])):
			shots.append([float(s.get_slice(":", 0)), v])
	# The time asked for is the film's; the sea and the wheel are LATE behind it
	var seat: Array[Transform3D] = [Transform3D.IDENTITY]
	var step := func(time: float, view: String) -> void:
		var t := time - LATE
		helm.at(t)
		var way := helm.course.transform
		var ride := way * helm.boat.transform
		helm.dress()
		outside.at(time, t, way)
		if VIEWS.has(view) or opt.from:
			outside.dress(&"a")
			var spec: Array = [_vec(opt.from), _vec(opt.to), 40.0] if opt.from else VIEWS[view]
			var up := Vector3(0, ride.origin.y, 0)
			if opt.space == "scene":
				way = Transform3D.IDENTITY
				up = Vector3.ZERO
			cam.transform = Transform3D(Basis.IDENTITY, way * (spec[0] as Vector3) + up).looking_at(way * (spec[1] as Vector3) + up)
			cam.fov = spec[2]
		else:
			cam.transform = outside.eye
			cam.fov = outside.fov
			if LandingOutside.shot_at(time) == &"":
				cam.transform = way * helm.boat.transform * seat[0].interpolate_with(helm.eye, smoothstep(-0.1, 1.0, (time - LATE) / LandingOutside.HOOD + 1.0))
				cam.fov = helm.fov
			else:
				seat[0] = (way * helm.boat.transform).affine_inverse() * outside.eye
		if opt.fov:
			cam.fov = float(opt.fov)
		sea.at(t, ride)
		storm.at(t, ride)
		cam.near = outside.near
		# The lead's scene does this better: a dip while the coat goes, and never all black
		hood.color.a = 0.8 * smoothstep(0.35, 0.05, absf(time - LATE + LandingOutside.HOOD)) if LandingOutside.shot_at(time) == &"a" or time < LATE + 0.2 else 0.0
		island.at(t, cam.position)
	if opt.film:
		# part=2/3 is the second third of it, with the numbers it has in the whole
		var whole: Vector2 = LandingOutside.SHOTS[StringName(opt.film)]
		whole.y += float(opt.on)
		var rate := float(opt.rate)
		var all := roundi((whole.y - whole.x) * rate)
		var part := String(opt.part).split("/")
		var n := all * (int(part[0]) - 1) / int(part[1])
		var end := all * int(part[0]) / int(part[1])
		var log_ := FileAccess.open("%s/%s_%s.csv" % [opt.out, opt.film, part[0]], FileAccess.WRITE)
		for i in 30:
			step.call(maxf(whole.x + (n + i - 30) / rate, whole.x - 1.0), opt.film)
			await get_tree().process_frame
		while n < end:
			var from := maxf(whole.x + n / rate, whole.x + 0.0001)
			step.call(from, opt.film)
			await get_tree().process_frame
			if true:
				var e := cam.position
				var f := -cam.basis.z
				log_.store_csv_line(PackedStringArray([str(from), str(e.x), str(e.y), str(e.z), str(rad_to_deg(atan2(-f.x, -f.z))), str(rad_to_deg(asin(f.y))), str(e.y - sea.height(e.x, e.z, from - LATE)),
					str(((helm.course.transform * helm.boat.transform).affine_inverse() * e).x), str(((helm.course.transform * helm.boat.transform).affine_inverse() * e).z)]))
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [opt.out, opt.film, n], 0.92)
				n += 1
		print("SHOT film ", opt.film, " ", n)
		return
	if opt.bench == "shots":
		# Every shot at 20 pictures a second, one after the other: what the card needs, and how long the frame took in all
		# Whoever wants the card alone says when: go=<file>
		if opt.go:
			print("SHOT ready")
			while not FileAccess.file_exists(opt.go):
				await get_tree().create_timer(0.2).timeout
		var port := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(port, true)
		RenderingServer.render_loop_enabled = false
		for shot: StringName in LandingOutside.SHOTS:
			var span: Vector2 = LandingOutside.SHOTS[shot]
			var gpu: Array[float] = []
			var whole: Array[float] = []
			var when: Array[float] = []
			var last := Time.get_ticks_usec()
			var i := 0
			while span.x + i / 20.0 < span.y:
				step.call(maxf(span.x + i / 20.0, span.x + 0.0001), shot)
				# Not shown: the hidden display shows so slowly that the card goes to idle clocks and every time looks four times too long
				await get_tree().process_frame
				RenderingServer.force_draw(false, 0.05)
				var now := Time.get_ticks_usec()
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				whole.append((now - last) / 1000.0)
				when.append(span.x + i / 20.0)
				last = now
				i += 1
			var mhz := []
			OS.execute("nvidia-smi", ["--query-gpu=clocks.gr", "--format=csv,noheader"], mhz)
			await get_tree().process_frame
			# The first few belong to the shot before, and to what is made at the cut
			var first: float = whole.slice(0, 4).max()
			var g := gpu.slice(4)
			var worst := when[4 + g.find(g.max())]
			var over := g.filter(func(ms: float) -> bool: return ms > 16.7).size()
			g.sort()
			var w := whole.slice(4)
			w.sort()
			print("SHOT cost %s %s frames %d gpu median %.1f p99 %.1f worst %.1f at %.2f, over 16.7: %d; whole frame median %.1f p99 %.1f worst %.1f; at the cut %.1f; card at %s" % [shot, root.size, i,
				g[g.size() / 2], g[int(g.size() * 0.99)], g[-1], worst, over, w[w.size() / 2], w[int(w.size() * 0.99)], w[-1], first, String(mhz[0]).strip_edges() if mhz else "?"])
		return
	if opt.bench:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		for b: String in (opt.bench.split(",") if ":" in opt.bench else PackedStringArray(["a:0.5", "a:3", "a:6.8", "b:32", "c:42", "c:45", "d:57", "d:59.8"])):
			var when := float(b.get_slice(":", 1))
			var gpu: Array[float] = []
			var cpu := 0.0
			for i in 60:
				step.call(when - 1.0 + i / 60.0 if when > 1.0 else when + i / 600.0, b.get_slice(":", 0))
				await get_tree().process_frame
				if i >= 20:
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
					cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) / 40.0
			gpu.sort()
			print("SHOT bench %s %s gpu median %.2f ms, worst %.2f, cpu %.2f" % [b, root.size, gpu[20], gpu[-1], cpu])
		return
	for s: Array in shots:
		var t: float = s[0]
		var from := t - float(opt.warm)
		RenderingServer.render_loop_enabled = false
		while from < t:
			step.call(from, s[1])
			if t - from < 0.35:
				RenderingServer.render_loop_enabled = true
			await get_tree().process_frame
			from += 1.0 / 30.0
		step.call(t, s[1])
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%06.2f.jpg" % [opt.out, s[1], t], 0.93)
		print("SHOT %s %.2f boat %s" % [s[1], t, helm.boat.global_position.snapped(Vector3.ONE * 0.1)])

func _vec(s: String) -> Vector3:
	var p := s.split("/")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
