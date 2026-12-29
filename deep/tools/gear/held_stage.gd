extends Node
# Fixed breathing phase and camera, actual equipped scene, fill and sight alignment.

const ITEMS := [&"rivet_gun", &"breacher", &"spanner"]
const OTHER := [&"arc_lance", &"grapple", &"injector", &"flare", &"arms"]
var level: Level
var view: PlayerView
var hands: WeaponHands
var rid: RID
var folder: String

func capture(args: PackedStringArray) -> bool:
	folder = args[0]
	var extra := args.size() > 1 and args[1] == "extras"
	var paired := args.size() > 1 and args[1] == "paired"
	var bench := paired or (args.size() > 1 and args[1] == "bench")
	DirAccess.make_dir_recursive_absolute(folder)
	seed(3317)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"fov", 95.0)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"vsync", false)
	Game.loadout = Loadout.from_dict({weapons = ITEMS, current = "rivet_gun", loaded = {rivet_gun = 12, breacher = 2}})
	level = load("res://levels/l1_station/l1_station.tscn").instantiate()
	level.intro_cutscene = &""
	add_child(level)
	await get_tree().process_frame
	Quality.set_tier(Quality.HIGH, get_tree())
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	level.process_mode = Node.PROCESS_MODE_DISABLED
	view = level.player.view
	hands = level.player.arsenal.hands
	view.global_transform = Transform3D(Basis.IDENTITY, Vector3(4.8, 1.60, -35.2))
	view.camera.transform = Transform3D(Basis(Vector3.RIGHT, -.055), Vector3.ZERO)
	view.camera.make_current()
	view.hands.transform = Transform3D.IDENTITY
	rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("CAPTURE ", get_tree().root.size, " scale ", get_tree().root.scaling_3d_scale, " High ", RenderingServer.get_video_adapter_name())
	await get_tree().physics_frame
	for id: StringName in (OTHER if extra else ITEMS):
		hands.show_weapon(id, .3)
		var model: FpModel = hands.models[id]
		var anim := model.player
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		anim.stop()
		var clip := &"use" if id == &"arms" else &"idle"
		anim.play(clip)
		anim.seek(.20, true)
		anim.pause()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var m := mesh.get_active_material(i) as BaseMaterial3D
				print("MATERIAL ", id, " ", mesh.name, " ", m.resource_name, " ", m.albedo_texture.resource_path, " ", m.normal_texture.resource_path, " ", m.get_class(), " ", m.ao_enabled, " ", m.emission, " ", m.emission_energy_multiplier)
		for held in [false, true]:
			if extra and held and id != &"arc_lance":
				continue
			_pose(model, id, held)
			print("POSE ", id, " aim held ", held, " fov ", view.camera.fov, " muzzle ", hands.muzzle_position(), " ", hands.transform)
			for light in [false, true]:
				if bench and not light:
					continue
				view.lamp_on = light
				view._light(3.0)
				var label := "%s_%d_%d" % [id, int(held), int(light)]
				await get_tree().process_frame
				if paired:
					_paired(label, model)
				elif bench:
					_measure(label)
					# Bone attachments have now settled at the sampling pose.
					print("SETTLED ", label, " ", hands.muzzle_position(), " ", view.camera.fov, " ", hands.transform)
				else:
					for i in 10:
						RenderingServer.force_draw(false, 1.0 / 60)
					await RenderingServer.frame_post_draw
					var frame := get_viewport().get_texture().get_image()
					if frame.save_jpg(folder.path_join(label + ".jpg"), .98) != OK:
						return false
					print("FRAME ", label)
	level.queue_free()
	print("DONE hands")
	return true

func _pose(model: FpModel, id: StringName, held: bool) -> void:
	# WeaponHands._process at rest, with the clock-dependent breath set to zero.
	# The spanner cannot zoom. Holding aim leaves it in its normal stance.
	hands.transform = Transform3D.IDENTITY
	if id in WeaponHands.GESTURES or id == &"arms":
		view.camera.fov = Settings.vertical_fov()
		return
	var weapon := level.player.arsenal.info(id)
	var aim := held and weapon.kind in [WeaponData.Kind.GUN, WeaponData.Kind.BEAM]
	view.camera.fov = PlayerView.magnified(Settings.vertical_fov(), weapon.zoom if aim else 1.0)
	if aim and WeaponHands.SIGHTS.has(id):
		var s: Array = WeaponHands.SIGHTS[id]
		hands.transform = model.aligned(s[0], s[1], s[2])
	elif aim and WeaponHands.HELD_LOW.has(id):
		var low: Array = WeaponHands.HELD_LOW[id]
		var tilt := Basis.from_euler(low[1] * PI / 180.0)
		var wrist := WeaponHands.WRIST
		hands.transform = Transform3D(tilt, low[0] + wrist - tilt * wrist)

func _measure(label: String) -> void:
	var times: Array[float] = []
	for i in 204:
		RenderingServer.force_draw(false, 1.0 / 60)
		if i >= 60:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	times.sort()
	print("HELD %s median %.3f p95 %.3f ms | %d draws | texture %.2f MiB | video %.2f MiB" % [label, times[72], times[136],
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])

# Time the two sets of maps on the same mesh under the same light. Swapping
# ABBA cancels a linear drift in clocks. Absolute memory comes from bench.
func _paired(label: String, model: FpModel) -> void:
	var stem := FpModel.find_model(model.id).get_basename()
	var sources := []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var path := stem + "_" + ("arms" if mesh.name.begins_with("arms") else stem.get_file())
		for i in mesh.mesh.get_surface_count():
			var current := mesh.get_active_material(i) as BaseMaterial3D
			var original := current.duplicate() as BaseMaterial3D
			original.albedo_texture = load(path + "_color.jpg")
			original.normal_texture = load(path + "_normal.jpg")
			var packed: Texture2D = load(path + "_orm.jpg")
			if original is ORMMaterial3D:
				original.orm_texture = packed
			elif original is StandardMaterial3D:
				original.ao_texture = packed
				original.metallic_texture = packed
				original.roughness_texture = packed
			assert(original.albedo_texture and original.normal_texture and packed)
			sources.append([mesh, i, original, current])
	var deltas: Array[float] = []
	for repeat in 3:
		var medians: Array[float] = []
		for choice in [2, 3, 3, 2]:
			for row: Array in sources:
				row[0].set_surface_override_material(row[1], row[choice])
			var times: Array[float] = []
			for frame in 120:
				RenderingServer.force_draw(false, 1.0 / 60)
				if frame >= 40:
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			times.sort()
			medians.append(times[40])
		var delta := (medians[1] + medians[2] - medians[0] - medians[3]) / 2
		deltas.append(delta)
		print("ABBA ", label, " ", medians, " difference ", delta)
	deltas.sort()
	print("DELTA %s %.4f ms" % [label, deltas[1]])
	for row: Array in sources:
		row[0].set_surface_override_material(row[1], row[3])
