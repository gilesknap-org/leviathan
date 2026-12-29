extends Node3D
# One skeleton and two wardrobes. All comparisons share the camera, lights and pose.
var camera := Camera3D.new()
var folder: String
var mode: String
var actor: Brood
var lamp: SpotLight3D
var pieces: Array[Array] = []
var viewport: RID
var level: Level
var donor: PackedScene
var mask := 0
var ring: Transform3D
const CASE := Vector3(15.24, 0, 8.8)

func run() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	mode = args[1]
	donor = load(args[2])
	DirAccess.make_dir_recursive_absolute(folder)
	seed(5127)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"vsync", false)
	RenderingServer.render_loop_enabled = false
	viewport = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	Game.level_id = &"l5_engine"
	level = load("res://levels/l5_engine/l5_engine.tscn").instantiate()
	level.intro_cutscene = &""
	Game.loadout = Loadout.from_dict(level.test_loadout)
	add_child(level)
	level.player.invulnerable = true
	level.hud.visible = false
	level.player.view.lamp_on = false
	lamp = level.player.view.lamp.duplicate()
	lamp.light_energy = 5.5
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.add_child(lamp)
	camera.fov = Settings.vertical_fov()
	for i in 25:
		await get_tree().physics_frame
	actor = level.get("brood")
	actor.set_physics_process(false)
	actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ring = actor.global_transform
	_pair_meshes(actor.model.skeleton, true)
	print("VIEW ", get_viewport().size, " scale ", get_viewport().scaling_3d_scale, " fov ", camera.fov, " ", RenderingServer.get_video_adapter_name())
	print("RING ", ring, " 8 ", level.get_node("Play/Perches/Perch8").global_transform, " 17 ", level.get_node("Play/Perches/Perch17").global_transform)
	for i in 14:
		await get_tree().process_frame
		_draw()
	if mode in ["first", "wake", "all", "heart"]:
		await _wake(&"cs_heart" if mode == "heart" else &"l5_wake")
	if mode in ["wake", "heart"]:
		return
	actor.process_mode = Node.PROCESS_MODE_INHERIT
	actor.set_physics_process(false)
	# Short takes skip the wake, so the sleeping player has no clip to resume.
	if actor.model.player.assigned_animation.is_empty():
		actor.model.player.assigned_animation = &"idle"
	actor.model.freeze(false)
	actor.show()
	level.find_child("Shell", true, false).hide()
	level.player.place(Transform3D(Basis.IDENTITY, CASE * 1.73 + Vector3.UP * 0.2))
	if mode != "live":
		level.player.hide()
		level.hud.hide()
		for i in 40:
			await get_tree().process_frame
		level.hud.hide()
	camera.make_current()
	if mode == "targets":
		await _targets()
		return
	if mode == "slings":
		await _slings()
		return
	if mode == "bench":
		await _bench()
		await _studio()
		return
	if mode == "live":
		await _live()
		return
	_pose(1)
	for lit in 2:
		lamp.visible = bool(lit)
		for d: float in [6.0, 15.0]:
			_camera(CASE, d, 0, 2.53 if d == 6.0 else 3.45)
			await _pair("ring_%s_%s" % [d, lit])
	lamp.show()
	for yaw: int in [32, 90, 180, -90]:
		_camera(CASE, 10.5, yaw, 3.44)
		await _pair("turn_%d" % yaw)
	for pose: Array in [[1, 0, &"roar", 1.12], [1, 0, &"birth", 1.75], [1, 15, &"stagger", 1.12]]:
		_pose(pose[0], pose[1], pose[2], pose[3])
		_camera(CASE, 9.6, 9, 3.52)
		await _pair(pose[2])
	await _studies()
	if mode == "combined":
		await _targets()
	if mode in ["all", "survey"]:
		await _survey()
		await _studio()

func _wake(id: StringName) -> void:
	var eye := Vector3(24.12, 0.27, 10.36)
	level.player.place(Transform3D(Basis.looking_at((CASE - eye).slide(Vector3.UP)), eye))
	level.player.view.camera.make_current()
	Story.cutscene(id)
	for i in 4:
		await get_tree().process_frame
	var scene: Node
	for candidate: Cutscene in get_tree().get_nodes_in_group(&"cutscene"):
		if candidate.id == id and candidate.playing():
			scene = candidate
	assert(scene)
	var times := [1.95, 3.30, 5.36, 5.94, 6.36, 6.80, 7.24, 7.81, 8.48, 9.13]
	if id == &"cs_heart":
		times = [scene.on(&"heart_02", 2.62), scene.on(&"heart_02", 3.35)]
	for idx in times.size():
		var t: float = times[idx]
		while scene._time<t:
			await get_tree().process_frame
		_draw(6)
		await _pair("heart_%d" % idx if id == &"cs_heart" else "%s_%s" % [id, t])
	while Story.in_cutscene:
		await get_tree().process_frame

func _pair_meshes(sk: Skeleton3D, fighting: bool) -> void:
	pieces.clear()
	var old := donor.instantiate()
	var rigs := old.find_children("*", "Skeleton3D", true, false)
	var source := rigs[0] as Skeleton3D
	for i in source.get_bone_count():
		assert(source.get_bone_name(i) == sk.get_bone_name(i))
		assert(source.get_bone_rest(i).is_equal_approx(sk.get_bone_rest(i)))
	for m: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var n := sk.find_child(m.name, true, false)
		assert(n)
		m.owner = null
		m.reparent(sk, false)
		m.skeleton = m.get_path_to(sk)
		if fighting:
			for i in m.mesh.get_surface_count():
				var paint := m.get_active_material(i) as BaseMaterial3D
				var skin := EnemyModel.LivingMaterial.from_paint(paint, actor.blood == &"ichor")
				m.set_surface_override_material(i, skin)
				# Both costumes must flare and cool together during the live take.
				if paint.emission_enabled:
					actor.model._emitters.append([skin, paint.emission_energy_multiplier])
				actor.model.wounds.surfaces.append(skin)
		pieces.append([m, n])
	old.free()
	_switch(true)

func _switch(current: bool) -> void:
	for pair in pieces:
		pair[0].visible = not current
		pair[1].visible = current

func _draw(n := 1) -> void:
	for i in n:
		RenderingServer.force_draw(false, 1.0 / 60)

func _pair(label: String) -> void:
	actor.reset_physics_interpolation()
	camera.force_update_transform()
	await get_tree().process_frame
	for current: bool in [false, true]:
		_switch(current)
		_draw(4)
		var file := folder.path_join(label + ("_new.jpg" if current else "_old.jpg"))
		get_viewport().get_texture().get_image().save_jpg(file, 0.96)
	print("SHOT ", label)

func _pose(phase: int, losses := 0, clip := &"idle", time := 1.0) -> void:
	for j in 4:
		if (mask ^ losses) & (1 << j):
			if losses & (1 << j):
				actor.model.detach(actor._sacs[j], Vector3.UP)
			else:
				actor.model.restore(actor._sacs[j])
	mask = losses
	actor.phase = phase
	var anim := actor.model.player
	anim.play(clip, 0.0)
	anim.seek(time, true)
	anim.pause()

func _camera(at: Vector3, d: float, yaw: float, h := 3.35, direction := -2.094395) -> void:
	actor.global_position = at
	actor.global_rotation.y = direction + deg_to_rad(yaw)
	# For the two surface studies start at the nearest shell along the viewing axis.
	# Longer ranges use her floor mark, including the reference six and fifteen.
	if d < 3.0 and mode != "bench":
		d += float({0:2.0, 45:1.54, 90:3.91, 180:5.26}.get(int(yaw), 0.0))
	var from := at + Vector3.FORWARD.rotated(Vector3.UP, direction) * d + Vector3.UP * 1.85
	camera.look_at_from_position(from, at + Vector3.UP * h)
	actor.reset_physics_interpolation()

func _survey() -> void:
	for location: String in ["Ring", "Perch8", "Perch17"]:
		var base := CASE if location == "Ring" else (level.get_node("Play/Perches/" + location) as Node3D).global_position
		_pose(1 if location == "Ring" else (2 if location == "Perch8" else 3))
		for d: float in [1.0, 2.5, 6.0, 15.0]:
			for yaw: int in [0, 45, 90, 180]:
				_camera(base, d, yaw, 1.85 if d<3 else 3.18)
				for lit in 2:
					lamp.visible = bool(lit)
					await _pair("%s_%s_%s_%s" % [location, d, yaw, lit])
		if location != "Ring":
			_camera(base, 11, 0)
			var eye := camera.global_position
			eye.y = 1.82 if location == "Perch8" else 18.86
			camera.look_at_from_position(eye, base + Vector3.UP * 3.0)
			await _pair(location)
	await _slings()

func _slings() -> void:
	lamp.show()
	for loss in 16:
		_pose(1, loss)
		for yaw in [32, -32]:
			_camera(CASE, 8.7, yaw, 2.72)
			await _pair("loss_%d_%d" % [loss, yaw])
	_pose(3, 15, &"stagger", 1.3)
	_camera(CASE, 8.5, 32)
	camera.look_at_from_position(CASE + Vector3(3.7, 5.46, 3.92), CASE + Vector3.UP * 1.46)
	await _pair("high")

func _live() -> void:
	var player := level.player
	player.place(Transform3D(Basis.looking_at(Vector3(-0.866, 0, -0.5)), CASE + Vector3(8.2, 0.22, 4.6)))
	player.view.camera.make_current()
	player.view.lamp_on = true
	actor.set_physics_process(true)
	level.call("_sleep", false)
	var supplies := EngineBags.new()
	level.set("bags", supplies)
	level.add_child(supplies)
	var fight: EncounterZone = level.get("fight")
	fight.start()
	supplies.begin(fight, player)
	actor.dormant = false
	actor.alert(player.global_position, true)
	for i in 1120:
		await get_tree().physics_frame
		if i == 797:
			player.place(Transform3D(Basis.IDENTITY, Vector3(26.13, 17.33, 8.74)))
		var look := Basis.looking_at(actor.global_position + Vector3.UP * 2.86 - player.view.camera.global_position).get_euler()
		player.view.set_facing(look.y, look.x)
		if i in [22, 91, 135, 179, 226, 264, 346, 418, 476, 520, 565, 614, 668, 728, 806, 858, 931, 1006, 1105]:
			print("LIVE ", i, " ", actor.global_position, " ", actor.phase, " ", actor.model.player.current_animation)
			await _pair("live_%d" % i)
		if i in [170, 545, 914]:
			actor.take_hit(Hit.make(50000, &"melee", player, actor.aim_point(), Vector3.FORWARD))

func _bench() -> void:
	lamp.show()
	for view: Array in [["front", 6.0, 0, 0], ["close", 2.5, 17, 0], ["rear", 8.5, 176, 15], ["far", 15.0, 0, 0]]:
		_camera(CASE, view[1], view[2])
		_pose(2, view[3])
		await get_tree().process_frame
		for current: bool in [false, true, false, true]:
			_switch(current)
			var samples: Array[float] = []
			for i in 165:
				_pose(2, view[3], &"idle", fposmod(i / 60.0, 1.4))
				await get_tree().process_frame
				_draw()
				if i >= 94:
					samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			samples.sort()
			print("COST ", view[0], " ", current, " median ", samples[35], " p90 ", samples[63], " max ", samples.back(), " VRAM ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

func _studio() -> void:
	actor.reparent(self)
	level.hide()
	lamp.hide()
	camera.environment = Environment.new()
	var env := camera.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("384247")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0dce6")
	env.ambient_light_energy = 0.73
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	for spec: Array in [[Vector3(-36, -146, 0), "fff1de", 2.4], [Vector3(-27, 47, 0), "bddfff", 1.7]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_color = Color(spec[1])
		sun.light_energy = spec[2]
		sun.shadow_enabled = true
		add_child(sun)
	Build.part(self, Build.block(Vector3(20, 0.1, 20), 0.01), Build.paint("414b51", 0.05, 0.78)).position = Vector3(0, 99.95, 0)
	var at := Vector3(0, 100, 0)
	_pose(1)
	if mode == "bench":
		# An eight-metre subject still fills the screen at the near marks.
		for distance: float in [10.0, 25.0, 40.0, 60.0, 100.0, 180.0]:
			_camera(at, distance, 45, 3.4, 0)
			await get_tree().process_frame
			for current: bool in [false, true]:
				_switch(current)
				_draw(5)
				var count := RenderingServer.viewport_get_render_info(viewport,
					RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
					RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
				print("LOD ", distance, " rebuilt ", current, " ", count)
		return
	for d: float in [1.0, 2.5, 6.0, 10.0, 15.0, 25.0]:
		for yaw: int in [0, 45, 90, 180]:
			_camera(at, d, yaw, 1.82 if d<3 else 3.4, 0)
			await _pair("studio_%s_%s" % [d, yaw])
			if yaw == 45:
				print("LOD ", d, " ", RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	for clip: StringName in [&"idle", &"climb", &"attack_a", &"attack_b", &"slam", &"spit", &"birth", &"stagger", &"hit", &"death_a"]:
		_camera(at, 12.5, 32, 3.28, 0)
		for frame in 8:
			_pose(2, 15 if clip in [&"death_a", &"stagger"] else 0, clip, actor.model.length(clip) * (frame + 0.5) / 8)
			await _pair("%s_%s" % [clip, frame])


func _studies() -> void:
	_pose(1)
	lamp.show()
	for yaw in [14, 27, -27, 55, 90, -90, 148]:
		_camera(CASE, 15, yaw, 3.2)
		await _pair("side_%d" % yaw)
	_camera(CASE, 8, 0)
	for label in ["figure", "bag", "mouth"]:
		var at := actor.global_transform * Vector3(0, 2.24, -1.976)
		if label == "bag":
			at = actor.global_transform * Vector3(0.98, 1.24, -1.431)
		if label == "mouth":
			_pose(1, 0, &"roar", 1.09)
			await get_tree().process_frame
			var bone := actor.model.skeleton.find_bone("head")
			var aim := actor.model.skeleton.global_transform * actor.model.skeleton.get_bone_global_pose(bone)
			at = aim * Vector3(0, 0.92, 0)
			camera.look_at_from_position(at + aim.basis.y.normalized() * 3.0, at)
		else:
			camera.look_at_from_position(at - actor.global_basis.z * 3.0, at)
		await _pair(label)
		lamp.hide()
		await _pair(label + "_off")
		lamp.show()

# Render an ID pass on the same skeleton. The flat colours identify visible
# skin by its principal bind, so the leg in front of a sac still conceals it.
func _colour_binds(m: MeshInstance3D) -> void:
	var palette: Array[Color] = []
	for i in m.skin.get_bind_count():
		var bind := String(m.skin.get_bind_name(i))
		var colour := Color.BLACK
		if bind in ["belly", "belly2", "womb"]:
			colour = Color.MAGENTA
		elif bind.begins_with("sac_"):
			colour = Color.BLUE
		elif bind.begins_with("neck") or bind.begins_with("gul"):
			colour = Color.CYAN
		elif bind in ["body", "body_2", "host"] or bind.begins_with("arm"):
			colour = Color.YELLOW
		elif bind == "head" or bind.begins_with("ja") or bind.begins_with("crown"):
			colour = Color.GREEN
		palette.append(colour)
	var out := ArrayMesh.new()
	for j in m.mesh.get_surface_count():
		var arrays := m.mesh.surface_get_arrays(j)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var rgb := PackedColorArray()
		rgb.resize(arrays[Mesh.ARRAY_VERTEX].size())
		var stride := bones.size() / rgb.size()
		for i in rgb.size():
			var top := stride * i
			for k in range(top + 1, stride * (i + 1)):
				if weights[k] > weights[top]:
					top = k
			rgb[i] = palette[bones[top]]
		arrays[Mesh.ARRAY_COLOR] = rgb
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = paint
	m.mesh = out

func _targets() -> void:
	lamp.show()
	for prefix: String in ["lit", "id"]:
		if prefix == "id":
			actor.reparent(self)
			level.hide()
			camera.environment = Environment.new()
			camera.environment.background_mode = Environment.BG_COLOR
			camera.environment.background_color = Color.BLACK
			for pair in pieces:
				for m: MeshInstance3D in pair:
					_colour_binds(m)
		for setting: Array in [[0, &"idle", 1.0], [14, &"idle", 1.0], [55, &"idle", 1.0], [90, &"idle", 1.0], [148, &"idle", 1.0], [0, &"roar", 1.12], [0, &"stagger", 1.12], [0, &"spit", 1.28]]:
			var clip: StringName = setting[1]
			_pose(1, 15 if clip == &"stagger" else 0, clip, setting[2])
			_camera(CASE, 15.0, setting[0], 3.2)
			await _pair("%s_%s_%s" % [prefix, clip, setting[0]])
			if prefix == "lit" and setting[0] == 0:
				var focal := FileAccess.open(folder.path_join("%s.tsv" % clip), FileAccess.WRITE)
				for item: Array in [["head", 0.825], ["gul1", 0.25], ["sac_1", 0.42], ["sac_2", 0.42]]:
					var pixel := camera.unproject_position(actor.model.bone_position(item[0], item[1]))
					focal.store_line("%s\t%f\t%f" % [item[0], pixel.x, pixel.y])
				focal.close()
