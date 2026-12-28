extends Node
# SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/creature_film.gd -- <folder> [id]
# Identical trajectories and lighting for both builds. Each strip samples eight frames.

# Measure inside the skeleton pass, between two empty modifiers. Includes
# the existing hider and spin. No test branches or clock reads in gameplay.
class Probe extends SkeletonModifier3D:
	var start: Probe
	var stamp := 0
	var samples := PackedInt32Array()

	func _process_modification_with_delta(_dt: float) -> void:
		if start:
			samples.append(Time.get_ticks_usec() - start.stamp)
		else:
			stamp = Time.get_ticks_usec()

var camera := Camera3D.new()
var folder: String
var kind := "host"
var stage := Node3D.new()
var height: float

func run() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	if args.size() > 1:
		kind = args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	var prefs := get_tree().root.get_node("Settings")
	prefs.volatile = true
	prefs.put(&"quality", 2)
	prefs.put(&"resolution", 1.0)
	prefs.put(&"vsync", false)
	# Xvfb presentation can take far longer than drawing the actual scene.
	RenderingServer.render_loop_enabled = false
	seed(127)
	get_tree().root.add_child(stage)
	stage.add_child(camera)
	camera.fov = 51
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("27343a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("afc5d2")
	env.ambient_light_energy = 0.57
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	camera.environment = env
	for spec: Array in [[Vector3(-41, -138, 0), "fff0dc", 2.35], [Vector3(-17, 50, 0), "95c6ff", 1.8]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_color = Color(spec[1])
		sun.light_energy = spec[2]
		sun.shadow_enabled = true
		stage.add_child(sun)
	_floor(Vector3(14, 0.1, 14), Vector3(0, -0.05, 0))
	_floor(Vector3(4, 0.1, 10), Vector3(10, -0.054, 0), atan(0.36))
	for i in range(-12, 13):
		_floor(Vector3(4, 0.16, 0.4), Vector3(20, i * 0.16 - 0.08, -i * 0.4))
	await get_tree().physics_frame
	print("VIEW ", get_tree().root.size, " scale ", get_tree().root.scaling_3d_scale, " ", RenderingServer.get_video_adapter_name())
	if kind == "bench":
		await _bench()
	else:
		var e := _make(kind)
		height = e.model.info.height
		e.model.move(0, 1.0 / 60)
		_frame(e, 0.0, 2.5)
		for i in 45:
			await get_tree().process_frame
			RenderingServer.force_draw(false, 1.0 / 60)
		for d: float in [1.0, 2.5, 6.0, 15.0]:
			for yaw: int in [0, 45, 90, 180]:
				_frame(e, deg_to_rad(yaw), d)
				for i in 4:
					await get_tree().process_frame
				await _shot("view_%s_%d" % [d, yaw])
		e.free()
		for x: int in [10, 20]:
			for action: String in ["walk", "run", "turn", "attack_a", "hit", "death"]:
				await _strip(action, x)
	stage.queue_free()
	await get_tree().process_frame

func _make(id: String) -> Enemy:
	var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
	e.name = "Subject_" + id
	stage.add_child(e)
	e.set_physics_process(false)
	e.agent.avoidance_enabled = false
	e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return e

func _floor(size: Vector3, at: Vector3, pitch := 0.0) -> void:
	var ground := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	holder.shape = shape
	ground.add_child(holder)
	ground.position = at
	ground.rotation.x = pitch
	Build.part(ground, Build.block(size, 0.012), Build.paint("445259", 0.26, 0.76))
	stage.add_child(ground)

func _frame(e: Enemy, yaw: float, distance: float) -> void:
	var at := e.position + Vector3.UP * height * (0.68 if distance == 1.0 else 0.49)
	camera.look_at_from_position(at + Vector3(sin(yaw), 0.14, -cos(yaw)).normalized() * distance, at)

func _strip(action: String, x: int) -> void:
	var e := _make(kind)
	var m := e.model
	var speed := m._stride(action, 0.0) if action in ["walk", "run"] else 0.0
	var ticks := int(m.length(action) * 60.0) if m.has_clip(action) else 78
	if action == "death":
		ticks = 92
	for i in range(-18, ticks):
		await get_tree().physics_frame
		if e.alive:
			var z := speed * (ticks * 0.5 - i) / 60.0
			e.position = Vector3(x, -z * (0.36 if x == 10 else 0.4), z)
			if action == "turn":
				e.rotation.y = maxf(i, 0) * 1.75 / ticks
			m.move(speed, 1.0 / 60.0)
			_frame(e, 0.95, height * 1.46)
			if i == 1:
				var h := Hit.make(22, &"rivet", null, e.position + Vector3(0.09, height * 0.69, -0.13), Vector3(-0.5, 0.1, 0.85), 3.0)
				match action:
					"attack_a": m.play_attack(&"attack_a", m.contact(&"attack_a"))
					"hit":
						e.damaged.emit(h)
						m.flinch(h)
					"death":
						e.damaged.emit(h)
						e.alive = false
						m.disable_hitboxes()
						m.die(h)
		if i >= 0 and i % maxi(1, ticks / 8) == 0 and i / (ticks / 8) < 8:
			await _shot("%s_%s_%d" % ["slope" if x == 10 else "stairs", action, i / (ticks / 8)])
	e.free()

func _shot(label: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false, 1.0 / 60)
	get_tree().root.get_texture().get_image().save_jpg(folder.path_join(label + ".jpg"), 0.94)

func _bench() -> void:
	var crowd: Array[Enemy] = []
	var probes: Array[Probe] = []
	for i in 10:
		var e := _make(["host", "skitter", "spitter", "stalker", "warden"][i % 5])
		e.position = Vector3((i % 5 - 2) * 1.9 + (i / 5) * 0.6, 0, i / 5 * 2)
		crowd.append(e)
		var start := Probe.new()
		var end := Probe.new()
		end.start = start
		var sk := e.model.skeleton
		sk.add_child(start)
		sk.move_child(start, 0)
		sk.add_child(end)
		probes.append(end)
	camera.look_at_from_position(Vector3(0, 2.6, -6.3), Vector3(0, 0.9, 0))
	var port := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var samples: Array[float] = []
	var begin := 0
	for i in 300:
		await get_tree().physics_frame
		if i == 60:
			begin = Time.get_ticks_usec()
		for e in crowd:
			e.position.z -= 0.012
			e.model.move(0.72, 1.0 / 60)
		RenderingServer.force_draw(false, 1.0 / 60)
		if i >= 60:
			samples.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
	samples.sort()
	print("TEN wall ms ", (Time.get_ticks_usec() - begin) / 240000.0, " GPU ms median ", samples[120], " p95 ", samples[228], " max ", samples.back())
	var all := 0.0
	for i in probes.size():
		var us := probes[i].samples.slice(60)
		us.sort()
		if not us:
			push_error("No modifier callback")
			continue
		var total := 0
		for sample in us:
			total += sample
		all += float(total) / us.size()
		print("POSE ", crowd[i].id, " mean us ", float(total) / us.size(), " median ", us[us.size() / 2], " p95 ", us[int(us.size() * 0.95)])
	print("TEN mean us per skeleton ", all / probes.size())
	await _shot("ten")
