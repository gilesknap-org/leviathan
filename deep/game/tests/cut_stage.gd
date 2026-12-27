extends Node

## Made in the picture: for the flat drawing, as a mesh came, as a thing came, while drawing it (this one waits), and the finer ones made aside.
const PIPES: Array[Performance.Monitor] = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]

var _clock := -1.0
var _heard: Array[String] = []
var _born: Level
var _planes: Array[Plane] = []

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
	var level: Level
	var opening := &""
	if opt.has("real"):
		# A hidden display copies every picture by hand, which at 4K takes longer than drawing it: a small window shows a big picture.
		var root := get_tree().root
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		var big: PackedStringArray = String(opt.get("size", "3840x2160")).split("x")
		root.content_scale_size = Vector2i(int(big[0]), int(big[1]))
		# As the game comes in: read ahead, drawn once under the black. A chapter's own opening then begins by itself.
		Quality.set_tier(int(opt.get("tier", "2")), get_tree())
		Settings.put(&"resolution", float(opt.get("resolution", "1")))
		get_tree().node_added.connect(func(node: Node) -> void:
			if node is Level:
				node.ready.connect(func() -> void: _born = node, CONNECT_ONE_SHOT)
				if node.intro_cutscene != id:
					node.intro_cutscene = &"")
		Game._enter(StringName(opt.level), 0.1)
		while not _born:
			await get_tree().process_frame
		level = _born
		opening = level.intro_cutscene
		if opening != id:
			# The rest is read while one plays on to the scene
			while Game._busy:
				await get_tree().process_frame
			await get_tree().create_timer(12.0).timeout
	else:
		var packed: PackedScene = load("res://levels/%s/%s.tscn" % [opt.level, opt.level])
		level = packed.instantiate() as Level
		opening = level.intro_cutscene
		level.intro_cutscene = &""
		get_tree().root.add_child(level)
		get_tree().current_scene = level
	if not (opt.has("real") and opening == id):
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
	elif not (opt.has("real") and opening == id):
		Story.cutscene(id)
	Story.cutscene_finished.connect(func(_i: StringName) -> void: ended[0] = true)
	var shot := 0
	var seen := ""
	var cost := {}
	var port := get_viewport().get_viewport_rid()
	if opt.has("real"):
		RenderingServer.viewport_set_measure_render_time(port, true)
		# Settings goes by the window, which is small here
		RenderingServer.gi_set_use_half_resolution(true)
	elif opt.has("cost"):
		Quality.set_tier(int(opt.get("tier", "2")), get_tree())
		Settings.put(&"resolution", 1.0)
		RenderingServer.viewport_set_measure_render_time(port, true)
	var whole := opt.has("film") or opt.has("cost") or opt.has("real")
	# film=5: five pictures a second as files, for a computer without a graphics card
	var rate := float(opt.get("film", "0"))
	var due := 0.0
	var count := 0
	var probe: Node
	# A level may take a moment before its scene begins
	for i in (100000 if opt.has("real") else 400):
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
	var laps: Array[Array] = []
	var last := Time.get_ticks_usec()
	# without=blur or without=<name of a node>: is it that?
	var gone := String(opt.get("without", ""))
	var drawn := [0, 0]
	var ahead := func() -> void:
		if not is_inside_tree() or not is_instance_valid(level):
			return
		if gone == "blur" and get_viewport().get_camera_3d().attributes is CameraAttributesPractical:
			get_viewport().get_camera_3d().attributes.dof_blur_far_enabled = false
			get_viewport().get_camera_3d().attributes.dof_blur_near_enabled = false
		elif gone and level.find_child(gone, true, false):
			(level.find_child(gone, true, false) as Node3D).hide()
		drawn[0] = Time.get_ticks_usec()
	var behind := func() -> void: drawn[1] = Time.get_ticks_usec() - drawn[0]
	RenderingServer.frame_pre_draw.connect(ahead)
	RenderingServer.frame_post_draw.connect(behind)
	print("FILM begins at frame %d" % Engine.get_frames_drawn())
	while not ended[0] and _clock < 300.0:
		await get_tree().process_frame
		_clock += get_process_delta_time()
		if opt.has("skip") and _clock >= float(opt.skip):
			Input.action_press(&"interact")
		seen = _watch(id, seen)
		if probe:
			probe.look(_clock, get_process_delta_time())
		if opt.has("stop") and _clock >= float(opt.stop):
			break
		if opt.has("hold") and _clock >= float(opt.hold):
			await _hold_still(id, opt.out)
			break
		if opt.has("real"):
			var now := Time.get_ticks_usec()
			laps.append([_clock, seen.get_slice(" ", 0) + " " + seen.get_slice(" ", 1), (now - last) / 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(port),
				RenderingServer.viewport_get_measured_render_time_cpu(port) + RenderingServer.get_frame_setup_time_cpu(), drawn[1] / 1000.0,
				PIPES.map(func(m: Performance.Monitor) -> int: return int(Performance.get_monitor(m)))])
			last = now
			var cam := get_viewport().get_camera_3d()
			var planes := cam.get_frustum()
			if laps.size() > 1 and laps[-1][6][2] - laps[-2][6][2] > 5 and _planes:
				_newcomers(planes)
			_planes = planes
		elif opt.has("cost"):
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
	RenderingServer.frame_pre_draw.disconnect(ahead)
	RenderingServer.frame_post_draw.disconnect(behind)
	Input.action_release(&"interact")
	for part: String in cost:
		# The first few belong to the shot before
		var times_: Array = cost[part].slice(4)
		if times_:
			var worst: float = times_.max()
			var when := times_.find(worst)
			times_.sort()
			print("COST %s %s %s: median %.1f ms, 95 of 100 under %.1f, worst %.1f in picture %d of %d" % [id, get_tree().root.size, part, times_[times_.size() / 2], times_[int(times_.size() * 0.95)], worst, when, times_.size()])
	if laps:
		_tell_laps(id, laps)
		get_viewport().get_texture().get_image().save_jpg("%s.jpg" % opt.out, 0.9)
	if probe:
		probe.tell()
	RenderingServer.render_loop_enabled = true
	print("  %6.2f  handed back at %s, facing %.0f, controlled %s, weapon %s; was at %s" % [_clock, player.global_position.snapped(Vector3.ONE * 0.1),
		rad_to_deg(player.view.yaw), player.controlled, Game.loadout.current, (before[0] as Vector3).snapped(Vector3.ONE * 0.1)])
	print("  flags set: %s" % [Game.flags.keys().filter(func(f: Variant) -> bool: return Game.flags[f] != before[1].get(f))])
	# Each picture from now on is seen from the player's own head, the first one too
	var off := 0.0
	for i in 45:
		await RenderingServer.frame_pre_draw
		var eye := player.global_position + Vector3.UP * player.motor.eye
		off = maxf(off, get_viewport().get_camera_3d().global_position.distance_to(eye))
		await get_tree().process_frame
	print("EYE %s: at most %.2f m from the head after the scene" % [id, off])
	print("FILM ends at frame %d" % Engine.get_frames_drawn())
	if not whole:
		await _snap(opt.out, shot)

## The scene stands still, and what is in the picture is taken away and put back in turns: what each thing costs the card.
## Shadows of things that stand still are not drawn anew, so they cost less here than in the scene.
func _hold_still(id: StringName, out: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var camera := get_viewport().get_camera_3d()
	var world := camera.get_world_3d()
	var tries := {"nothing": [func() -> void: pass, func() -> void: pass]}
	var blur := camera.attributes as CameraAttributesPractical
	if blur:
		var was := [blur.dof_blur_far_enabled, blur.dof_blur_near_enabled]
		tries["blur %s" % [was]] = [func() -> void:
			blur.dof_blur_far_enabled = false
			blur.dof_blur_near_enabled = false, func() -> void:
			blur.dof_blur_far_enabled = was[0]
			blur.dof_blur_near_enabled = was[1]]
	var env := camera.environment if camera.environment else world.environment
	for effect: StringName in [&"sdfgi_enabled", &"volumetric_fog_enabled", &"ssr_enabled", &"ssao_enabled", &"glow_enabled"]:
		if env and env.get(effect):
			tries[effect] = [env.set.bind(effect, false), env.set.bind(effect, true)]
	for light: Light3D in get_tree().root.find_children("*", "Light3D", true, false):
		var reach: float = light.omni_range if light is OmniLight3D else light.spot_range if light is SpotLight3D else 0.0
		if light.is_visible_in_tree() and light.light_energy > 0.01 and light.global_position.distance_to(camera.global_position) < reach + 12.0:
			var name_ := "%s%s %.1f m, reach %.1f" % [light.get_path().get_concatenated_names().right(46), " SHADOW" if light.shadow_enabled else "", light.global_position.distance_to(camera.global_position), reach]
			tries["light " + name_] = [light.hide, light.show]
			if light.shadow_enabled:
				tries["shadow only " + name_] = [light.set.bind(&"shadow_enabled", false), light.set.bind(&"shadow_enabled", true)]
	for geo: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if geo.is_visible_in_tree() and geo.transparency == 0.0 and camera.is_position_in_frustum(geo.global_transform * geo.get_aabb().get_center()):
			var mat := geo.material_override as ShaderMaterial
			if geo is MeshInstance3D and geo.mesh and geo.mesh.get_surface_count():
				mat = geo.get_active_material(0) as ShaderMaterial
			if mat and mat.shader and mat.shader.resource_path:
				var key := "shader " + mat.shader.resource_path.get_file()
				if key not in tries:
					tries[key] = [func() -> void: pass, func() -> void: pass, []]
				tries[key][2].append(geo)
	for key: String in tries:
		if tries[key].size() > 2:
			var all: Array = tries[key][2]
			tries[key] = [func() -> void:
				for g: Node3D in all:
					g.hide(), func() -> void:
				for g: Node3D in all:
					g.show()]
	for i in 60:
		await get_tree().process_frame
	var rows: Array = []
	for key: String in tries:
		var full := await _card(12)
		tries[key][0].call()
		var less := await _card(12)
		tries[key][1].call()
		rows.append([full - less, full, key])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# How it looks without each of the dearest
	await _shoot(out + "_whole.jpg")
	for i in mini(8, rows.size()):
		tries[rows[i][2]][0].call()
		await _shoot("%s_%d.jpg" % [out, i])
		tries[rows[i][2]][1].call()
	for row: Array in rows:
		if row[0] > 0.12 or row[2] == "nothing":
			print("PART %s %5.2f ms of %.1f: %s" % [id, row[0], row[1], row[2]])
	get_tree().paused = false

## What has come into view with this picture, by kind and paint.
func _newcomers(planes: Array[Plane]) -> void:
	var told := {}
	for node: VisualInstance3D in get_tree().root.find_children("*", "VisualInstance3D", true, false):
		if not node.is_visible_in_tree():
			continue
		var box := node.global_transform * node.get_aabb()
		var sees := func(p: Plane) -> bool: return p.is_point_over(box.get_support(-p.normal))
		if planes.any(sees) or not _planes.any(sees):
			continue
		var paint := ""
		if node is MeshInstance3D and node.mesh and node.mesh.get_surface_count():
			var mat: Material = node.get_active_material(0)
			if mat is ShaderMaterial and mat.shader:
				paint = mat.shader.resource_path.get_file()
			elif mat is BaseMaterial3D:
				paint = "plain" + (" SKIN" if mat.subsurf_scatter_enabled else "")
		var key := "%s %s%s" % [node.get_class(), paint, " SHADOW" if node is Light3D and node.shadow_enabled else ""]
		told.get_or_add(key, []).append(String(node.get_parent().name) + "/" + String(node.name))
	for key: String in told:
		print("NEW %.2f %s: %d, %s" % [_clock, key, told[key].size(), ", ".join(told[key].slice(0, 5))])

func _shoot(path: String) -> void:
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture.resize(1920, 1080)
	picture.save_jpg(path, 0.9)

func _card(count: int) -> float:
	for i in 8:
		await get_tree().process_frame
	var all: Array[float] = []
	for i in count:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	all.sort()
	return all[count / 2]

## Every picture as it came, in real time: the heaviest second, and each one that kept the eye waiting.
func _tell_laps(id: StringName, laps: Array[Array]) -> void:
	var parts := {}
	var cards := {}
	var heavy := [0.0, 0.0, ""]
	var from := 0
	var sum := 0.0
	var card := 0.0
	var hot := [0.0, 0.0, ""]
	for i in laps.size():
		var lap := laps[i]
		if i:
			parts.get_or_add(lap[1], []).append(lap[2])
			cards.get_or_add(lap[1], []).append(lap[3])
			sum += lap[2]
			card += lap[3]
			while sum > 1000.0 and from < i:
				if sum / (i - from) > heavy[0]:
					heavy = [sum / (i - from), lap[0], lap[1]]
				if card / (i - from) > hot[0]:
					hot = [card / (i - from), lap[0], lap[1]]
				from += 1
				sum -= laps[from][2]
				card -= laps[from][3]
			if lap[2] > 33.0:
				print("SLOW %s %6.2f s, %s: %.0f ms (card %.1f, before it %.1f, drawing %.1f, pipelines %s; next %.0f)" % [id, lap[0], lap[1], lap[2], lap[3], lap[4], lap[5],
					range(PIPES.size()).map(func(k: int) -> int: return lap[6][k] - laps[i - 1][6][k]), laps[i + 1][2] if i + 1 < laps.size() else 0.0])
	for part: String in parts:
		var all: Array = parts[part]
		all.sort()
		cards[part].sort()
		print("COST %s %s %s: median %.1f ms, 95 of 100 under %.1f, longest %.1f, %d pictures; the card alone %.1f" % [id, get_viewport().get_texture().get_size(), part, all[all.size() / 2], all[int(all.size() * 0.95)], all[-1], all.size(), cards[part][all.size() / 2]])
	var port := get_viewport()
	print("DRAWN %s: %s, scale %.2f mode %d, tier %d, msaa %d taa %s" % [id, port.get_texture().get_size(), port.scaling_3d_scale, port.scaling_3d_mode, Quality.tier, port.msaa_3d, port.use_taa])
	print("HEAVIEST %s: a second at %.1f ms a picture, up to %.2f s, %s; for the card alone %.1f ms, up to %.2f s, %s" % ([id] + heavy + hot))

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
