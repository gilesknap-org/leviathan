extends Node
# Kettle on the third visit. Keep the actual residents in their own places.
var folder: String
var camera := Camera3D.new()
var lamp: SpotLight3D
var level: Level
var originals := ""

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	if args.size() > 2 and args[2].is_absolute_path():
		originals = args[2]
		args.remove_at(2)
		DirAccess.make_dir_recursive_absolute(folder.path_join("before"))
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"vsync", false)
	SaveFile.path = "user://portraits_only.json"
	RenderingServer.render_loop_enabled = false
	seed(180)
	var chapter := args[1] if args.size() > 1 else "kettle"
	var id := {"kettle": "kettle", "later": "l3_cisterns", "workings": "l2_workings"}[chapter] as String
	Game.level_id = StringName(id)
	Game.flags["kettle_scratch"] = true
	Game.flags["saved_dobbs"] = true
	Game.flags["saved_anselm"] = true
	level = (load("res://levels/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
	if chapter == "kettle":
		level.set("chatter_stage", &"k3")
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	if chapter == "kettle":
		while not level.get("settled"):
			await get_tree().process_frame
	Quality.set_tier(Quality.HIGH, get_tree())
	var player := level.player
	player.invulnerable = true
	player.set_control(false)
	player.view.hands.hide()
	player.view.lamp_on = false
	level.hud.hide()
	level.add_child(camera)
	camera.fov = 48.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lamp = player.view.lamp.duplicate() as SpotLight3D
	camera.add_child(lamp)
	lamp.spot_angle = 27.0
	lamp.basis = Basis.IDENTITY
	camera.make_current()
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	for i in 45:
		await get_tree().physics_frame
		RenderingServer.force_draw(false, 1.0 / 60)
	print("VIEW ", get_tree().root.size, " scale ", get_tree().root.scaling_3d_scale, " tier ", Quality.tier)
	if "line" in args:
		await _line("olwen", &"ket_03")
		await _line("kit", &"kit_03")
	elif "cost" in args:
		await _cost(originals)
	elif chapter == "kettle":
		for who: String in ["olwen", "kit", "lamb", "dobbs", "anselm", "tully"]:
			if args.size() > 2 and who not in args:
				continue
			var actor := level.get_node("Play/" + who.capitalize()) as Survivor
			actor.set_physics_process(false)
			actor.set_process(false)
			# Turn from the radio and the jukebox to a visitor, within each resident's turn arc.
			if who in ["dobbs", "tully"]:
				actor.rotate_y(deg_to_rad(-150 if who == "dobbs" else -142))
			await _photo(who, actor.body, Vector3(1, 0, -0.12) if who == "dobbs" else -actor.global_basis.z)
		for i in 2:
			if args.size() > 2 and CoopSuit.WHO[i] not in args:
				continue
			var suit := CoopSuit.body(i)
			var model := suit.model()
			level.add_child(model)
			model.position = Vector3(2.2, 0, 3.5)
			suit.lit(false)
			await _photo(CoopSuit.WHO[i], model, Vector3.FORWARD)
			model.free()
	elif chapter == "later":
		await _photo("vance", level.get_node("Play/Vance"), Vector3(1.0, -0.02, -0.47))
	else:
		var model: Node3D = load("res://models/creatures/foreman.glb").instantiate()
		level.add_child(model)
		model.position = Vector3(1.55, -36, -13.4)
		model.rotation.y = PI
		await _photo("dunmore", model, Vector3.BACK)
	level.queue_free()
	await get_tree().process_frame

func _photo(who: String, model: Node3D, front: Vector3) -> void:
	var lips := model.find_child("Lips", true, false) as Lips
	var resting := lips._resting if lips else 0.0
	if lips and originals:
		lips._resting = 0.0
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for clips: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		if who == "dunmore":
			clips.play(&"idle")
		elif who in ["olwen", "kit", "lamb", "dobbs"] and clips.has_animation(&"listen"):
			clips.play(&"listen", 0.0)
		clips.seek(0.32, true)
		clips.pause()
	for i in 3:
		await get_tree().physics_frame
	var slots: Array = _compare(model, who, originals) if originals else []
	var original_lids := PackedFloat32Array()
	if lips and originals:
		lips._resting = resting
		for index in lips._blink:
			original_lids.append(lips._eyelids.get_blend_shape_value(index))
	var at := sk.global_position
	if sk.find_bone("eye_l") >= 0:
		at = sk.to_global((sk.get_bone_global_pose(sk.find_bone("eye_l")).origin + sk.get_bone_global_pose(sk.find_bone("eye_r")).origin) / 2)
	elif who == "tully":
		at = sk.to_global(sk.get_bone_global_pose(sk.find_bone("eye")).origin)
	else:
		var bone := sk.find_bone("miner_head" if who == "dunmore" else "head")
		at = sk.to_global(sk.get_bone_global_pose(bone).origin) + Vector3.UP * 0.07
	at.y -= 0.03
	var view := (front + Vector3.UP * 0.04).normalized()
	print("SUBJECT ", who, " ", at, " ", front)
	for distance: int in [1, 2]:
		camera.look_at_from_position(at + view * distance, at)
		camera.reset_physics_interpolation()
		# Steady value of PlayerView._light after adapting to the wall behind the subject.
		var reach := PlayerView.LAMP_NEAR
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - view * reach, Layers.WORLD)
		var wall := camera.get_world_3d().direct_space_state.intersect_ray(ray)
		var near := camera.global_position.distance_to(wall.position) / reach if wall else 1.0
		lamp.light_energy = 5.5 * lerpf(0.22, 1.0, near)
		for on: bool in [false, true]:
			lamp.visible = on
			for t in 3:
				await get_tree().process_frame
				camera.make_current()
			var file := "%s_%d_%d.jpg" % [who, distance, int(on)]
			var previous_pose: Array[Transform3D] = []
			for before in ([true, false] if originals else [false]):
				_switch(slots, before)
				if lips and originals:
					for i in original_lids.size():
						lips._eyelids.set_blend_shape_value(lips._blink[i], original_lids[i])
					if not before:
						lips._over()
				for i in 12:
					RenderingServer.force_draw(false, 1.0 / 60)
				if originals:
					# Catch movement between exposures, including the robot's
					# telescoping neck and the divers' separate helmet bones.
					for bone in sk.get_bone_count():
						var pose := sk.get_bone_global_pose(bone)
						if before:
							previous_pose.append(pose)
						elif not pose.is_equal_approx(previous_pose[bone]):
							push_error("Pose moved between exposures in " + file + " on " + sk.get_bone_name(bone))
				var target := folder.path_join("before") if before else folder
				get_viewport().get_texture().get_image().save_jpg(target.path_join(file), 0.97)

# Same instant of firelight and steam, with the original and relaxed eyelids respectively.
func _compare(figure: Node3D, who: String, old: String) -> Array[Array]:
	var slots: Array[Array] = []
	var prior := (load(old.path_join(who + ".scn")) as PackedScene).instantiate()
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		var source := prior.find_child(mesh.name, true, false) as MeshInstance3D
		if not source or mesh.material_override:
			continue
		for j in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(j) is ShaderMaterial:
				var original := source.mesh.surface_get_material(j)
				assert(original is StandardMaterial3D)
				slots.append([mesh, j, original, source.cast_shadow, mesh.cast_shadow, source.mesh, mesh.mesh])
	prior.free()
	return slots

func _switch(slots: Array, before: bool) -> void:
	for row in slots:
		if row[0].name.ends_with("_helmet") or row[0].name.ends_with("_visor"):
			row[0].mesh = row[5] if before else row[6]
		else:
			row[0].set_surface_override_material(row[1], row[2] if before else null)
		if row[3] != row[4]:
			row[0].cast_shadow = row[3] if before else row[4]

# Measure material cost in interleaved blocks on exactly the same frozen scene.
# Pass a directory of the original Godot imports, <who>.scn, as the last argument.
func _cost(old: String) -> void:
	var slots: Array[Array] = []
	var port := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var names := ["olwen", "kit", "lamb", "dobbs", "anselm", "tully", "marlow", "moss"]
	for i in names.size():
		var who: String = names[i]
		var figure: Node3D
		if i < 6:
			var person := level.get_node("Play/" + who.capitalize()) as Survivor
			person.set_process(false)
			figure = person.body
			if not person.seated:
				figure.play(&"listen")
				figure.settle()
		else:
			figure = CoopSuit.body(i-6).model()
			level.add_child(figure)
		figure.global_rotation = Vector3.ZERO
		figure.global_position = Vector3(4.8 + (float(i)-3.5)*0.71, 0.0, 4.8)
		slots.append_array(_compare(figure, who, old))
		figure.reset_physics_interpolation()
	print("MATERIALS ", slots.size())
	lamp.visible = true
	lamp.light_energy = 3.8
	for close in ["group", "face"]:
		var at := Vector3(4.8,1.38,4.8) if close == "group" else Vector3(2.315,1.55,4.62)
		camera.look_at_from_position(at + Vector3.FORWARD * (4.1 if close == "group" else 1.0),at)
		for t in 4:
			await get_tree().process_frame
		for block in 16:
			var before := block % 4 in [0,3]
			_switch(slots, before)
			for i in 8:
				RenderingServer.force_draw(false, 1.0 / 60)
			if block < 2:
				var target := folder.path_join("before") if before else folder
				get_viewport().get_texture().get_image().save_jpg(target.path_join(close + ".jpg"), 0.94)
			var gpu := PackedFloat32Array()
			var cpu := PackedFloat32Array()
			for i in 18:
				RenderingServer.force_draw(false, 1.0 / 60)
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(port) + RenderingServer.get_frame_setup_time_cpu())
			gpu.sort()
			cpu.sort()
			print("COST ", close, " ", block, " ", "old" if before else "new", " ", gpu[9], " ", cpu[9], " ", gpu[16])

func _line(who: String, line: StringName) -> void:
	var person := level.get_node("Play/" + who.capitalize()) as Survivor
	person.set_process(false)
	person.body.play(&"talk_a")
	person.body.settle()
	var sk: Skeleton3D = person.body.find_children("*", "Skeleton3D", true, false)[0]
	var lips := person.body.find_child("Lips", true, false) as Lips
	var face: MeshInstance3D = person.body.find_child(who + "_head", true, false)
	var mouth := face.find_blend_shape_by_name(&"mouth_open")
	lamp.visible = true
	lamp.light_energy = 2.65
	Story.line_started.emit(line)
	# Two seconds at 60 fps. Centre on the speaking actor, without changing pose.
	var index := 0
	for frame in 120:
		await get_tree().process_frame
		var at := sk.to_global((sk.get_bone_global_pose(sk.find_bone("eye_l")).origin + sk.get_bone_global_pose(sk.find_bone("eye_r")).origin) * 0.5)
		at.y -= 0.04
		camera.look_at_from_position(at - person.global_basis.z*0.88, at)
		if frame % 15 == 6:
			for i in 9:
				RenderingServer.force_draw(false, 1.0/60)
			var file := "%s_%02d.jpg" % [line,index]
			get_viewport().get_texture().get_image().save_jpg(folder.path_join(file), 0.97)
			print("LINE ", line," ",frame, " ",lips._clock, " ",face.get_blend_shape_value(mouth))
			index += 1
