extends SceneTree
# SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync \
#   --script "$PWD/tools/creatures/portrait.gd" -- skitter /absolute/output [all|sheet|quick|bench|studio|field|lamp|case|silhouette|wave] [locations.json]
# Each location is [name, floor x, y, z, camera yaw, facing offset]. Camera looks down -Z at yaw zero.

const STATION := [["canteen", 4.8, 0, -37.5, 0, -25], ["shop", 31.8, 0, -27.6, 90, 40],
		["pump", 34, -4, -73.0, 0, 150]]
var cam := Camera3D.new()
var actor: Node3D
var player: AnimationPlayer
var out: String
var height: float
var info: Dictionary
var creature: String
var mode: String
var studio: Node3D
var scene: PackedScene
var rid: RID

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	seed(5025)
	creature = args[0]
	out = args[1]
	mode = args[2] if args.size() > 2 else "all"
	DirAccess.make_dir_recursive_absolute(out)
	var settings := root.get_node_or_null("Settings")
	if settings:
		settings.volatile = true
		settings.put(&"resolution", 1.0)
	Quality.set_tier(Quality.HIGH, self)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	root.add_child(cam)
	cam.current = true
	cam.far = 900
	cam.fov = 74
	rid = root.get_viewport_rid()
	await process_frame
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("CAPTURE ", root.size, " scale ", root.scaling_3d_scale, " High ", RenderingServer.get_video_adapter_name())
	var base := "res://models/creatures/" + creature
	info = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	height = info.height
	scene = load(base + ".glb")
	actor = _subject()
	root.add_child(actor)
	player = actor.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_pose("idle", .05)
	var sk: Skeleton3D = actor.find_children("*", "Skeleton3D", true, false)[0]
	# Resolve this after startup. Enemy code needs the game's autoloads.
	var sizes: Script = load("res://enemies/body_map.gd")
	var boxes: Script = load("res://enemies/rig_hitboxes.gd")
	var keep: int = boxes.find_bone(sk, [info.get("head_bone", "head")]) if "head" in info.get("weak_bones", []) else -1
	for part in sizes.parts(creature, sk, [], keep):
		print("PART ", sk.get_bone_name(part.bone), " ", part.parent, " ", part.box)
	for m: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		print("MESH ", m.name, " ", m.mesh.get_surface_count(), " ", m.get_aabb())
	if mode not in ["field","six","lamp","wave"]:
		await _studio()
	if mode in ["all", "sheet", "bench", "field", "six", "lamp", "wave"]:
		var layout: Dictionary = {"level": "l1_station", "sites": STATION}
		if args.size() > 3:
			layout = JSON.parse_string(FileAccess.get_file_as_string(args[3]))
		await _location(layout.level, layout.sites.slice(0,1) if mode in ["six", "lamp", "wave"] else layout.sites)
	actor.queue_free()
	cam.queue_free()
	await load("res://tests/tidy.gd").up(self)
	print("DONE ", creature)
	quit()

# Keep the same framing, unscaled base look and exact clip sample on both
# builds. Full Enemy instances and motion modifiers are covered by creature_film.
func _subject() -> Node3D:
	var subject: Node3D
	var look := OS.get_environment("CREATURE_LOOK")
	if look:
		var looks: Script = load("res://enemies/creature_looks.gd")
		if looks.named(creature, look) < 0:
			push_error("Unknown creature look " + look)
			quit(1)
		subject = looks.actor(creature, look)
		print("LOOK ", look)
	else:
		subject = scene.instantiate() as Node3D
	var path := "res://enemies/living_material.gd"
	if not ResourceLoader.exists(path):
		return subject
	var living: Script = load(path)
	var copies := {}
	for mesh: MeshInstance3D in subject.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if not paint or paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if not copies.has(paint):
				var mat: ShaderMaterial = living.from_paint(paint, false)
				# A still should not depend on GPU readback or shader compilation time.
				mat.set_shader_parameter(&"pulse_amount", 0.)
				copies[paint] = mat
				print("PAINT ", paint.resource_name, " mapped ", mat.get_shader_parameter(&"mapped"))
			mesh.set_surface_override_material(i, copies[paint])
	return subject

func _pose(clip: String, fraction: float) -> void:
	player.play(clip)
	player.seek(player.current_animation_length * fraction, true)
	player.advance(0.)

func _save(label: String) -> void:
	for i in 4:
		RenderingServer.force_draw(false, 1./60)
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.save_jpg(out.path_join(label + ".jpg"), .97) != OK:
		push_error("Could not save " + label)
		quit(1)
	print("SHOT ", label)

func _studio() -> void:
	studio = Node3D.new()
	root.add_child(studio)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("343a41")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e0e7ef")
	env.ambient_light_energy = .32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = .36
	env.ssao_intensity = 2.1
	cam.environment = env
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(150,150)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("505961")
	mat.roughness = .84
	floor_mesh.material_override = mat
	studio.add_child(floor_mesh)
	for spec in [[Vector3(-48, -38, 0), 1.45, "fff2df"], [Vector3(-21, 146, 0), 2.0, "c2ddff"]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_color = Color(spec[2])
		light.shadow_enabled = true
		light.light_angular_distance = 5
		light.directional_shadow_max_distance = 35
		studio.add_child(light)
	await process_frame
	for dist: float in [1., 2.5, 6., 10., 15., 25.]:
		if mode == "silhouette" and dist != 6.:
			continue
		if mode == "quick" and dist > 2.5:
			continue
		var tag := str(int(dist)) if dist == floorf(dist) else str(dist)
		var focus := Vector3.UP * height * (.76 if dist == 1. and height > 1.6 else .52)
		cam.look_at_from_position(focus + Vector3(0, .28 if height < .85 else .105, 1).normalized() * dist, focus)
		for yaw: int in [0, 40, 90, 180]:
			actor.rotation_degrees.y = 180 + yaw
			if yaw == 40 and mode != "sheet":
				await _measure("lod_" + tag, false)
			if mode != "bench" and dist not in [10.,25.]:
				await _save("studio_%s_%03d" % [tag, yaw])
		if dist in [1., 6.] and (mode in ["case", "silhouette"] or (mode == "all" and creature == "skitter")):
			actor.rotation_degrees.y = 180
			cam.look_at_from_position(focus + Vector3.UP * dist, focus, Vector3.FORWARD)
			await _save("studio_%s_top" % tag)
	if mode in ["all", "sheet", "studio", "case"]:
		var clips := ["walk", "run", "attack_a", "hit", "death_a"]
		if mode == "case" or (mode == "all" and creature == "skitter"):
			clips.append_array(["cling", "leap"])
		for clip: String in clips:
			if not player.has_animation(clip):
				push_warning("Missing " + clip)
				continue
			actor.rotation_degrees.y = 225
			var centre := Vector3.UP * height * (.38 if clip == "death_a" else .53)
			var distance := maxf(1.36, height * 1.05) * (1.38 if clip == "death_a" else 1.)
			cam.look_at_from_position(centre + Vector3(0,.23,1).normalized() * distance, centre)
			for frame in 8:
				_pose(clip, frame / (8. if info[clip].get("loop", false) else 7.))
				await _save("%s_%d" % [clip, frame])
		_pose("idle", .05)
	cam.environment = null
	studio.queue_free()
	await process_frame

# Optional for shared NVIDIA workstations. A second render started during
# sampling invalidates the take. Never stop or change the other job.
func _busy() -> bool:
	if not OS.has_environment("CREATURE_QUIET_GPU"):
		return false
	var answer := []
	if OS.execute("nvidia-smi", ["pmon", "-c", "1"], answer) != 0:
		push_error("Cannot check GPU render activity")
		quit(1)
		return false
	for line in str(answer[0]).split("\n"):
		var fields := line.strip_edges().split(" ", false)
		if fields.size() >= 10 and fields[9] in ["godot", "blender"] and int(fields[1]) != OS.get_process_id():
			return true
	return false

func _quiet() -> void:
	if not OS.has_environment("CREATURE_QUIET_GPU"):
		return
	var start := Time.get_ticks_msec()
	while _busy() and Time.get_ticks_msec() - start < 90000:
		OS.delay_msec(1400)
	print("Other GPU renders before ", _busy(), " wait ms ", Time.get_ticks_msec() - start)

func _measure(label: String, field: bool) -> void:
	if field and mode == "bench":
		_quiet()
	await process_frame
	for i in (85 if field else 12):
		RenderingServer.force_draw(false, .011)
	var times: Array[float] = []
	for i in (55 if field else 9):
		RenderingServer.force_draw(false, .011)
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	times.sort()
	if field and mode == "bench" and OS.has_environment("CREATURE_QUIET_GPU"):
		print("Other GPU renders after ", _busy())
	print("BENCH %s gpu %.3f ms | %d prim | %d draws | texture %.2f MiB | video %.2f MiB" %
		[label, times[times.size()/2], RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576., RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.])

func _location(level_id: String, sites: Array) -> void:
	var level := (load("res://levels/%s/%s.tscn" % [level_id, level_id]) as PackedScene).instantiate()
	if "viewing" in level:
		level.set("viewing", true)
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	await process_frame
	Quality.set_tier(Quality.HIGH, self)
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	# Resolve these after startup. Both scripts refer to game autoloads.
	var hands: Script = load("res://core/weapons/weapon_hands.gd")
	var view: Script = load("res://core/player/player_view.gd")
	var near: float = view.LAMP_NEAR
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(.16, -.14, -.05)
	lamp.light_color = Color("ffe9c8")
	lamp.light_energy = 5.5
	lamp.spot_range = 26
	lamp.spot_angle = 27
	lamp.spot_angle_attenuation = 1.4
	lamp.spot_attenuation = 1.1
	lamp.shadow_enabled = true
	lamp.shadow_bias = .04
	lamp.light_volumetric_fog_energy = .35
	lamp.light_cull_mask = 0xFFFFF & ~hands.LAYER
	cam.add_child(lamp)
	for site: Array in sites:
		actor.position = Vector3(site[1],site[2],site[3])
		if site.size() > 6 and site[6]:
			await physics_frame
			var probe := PhysicsRayQueryParameters3D.create(actor.position + 1.8*Vector3.UP, actor.position + 3.0*Vector3.DOWN, Layers.WORLD)
			var floor_hit := actor.get_world_3d().direct_space_state.intersect_ray(probe)
			if floor_hit.is_empty():
				push_error("No floor at " + str(site))
				quit(1)
				return
			actor.position = floor_hit.position
			print("FLOOR ", site[0], " ", actor.position)
		actor.rotation_degrees.y = 180 + site[4] + site[5]
		var facing := Basis(Vector3.UP, deg_to_rad(site[4]))
		var focus := actor.position + Vector3.UP * .52 * height
		var range_z := sqrt(36.-pow(1.55-focus.y,2)) if mode == "six" else maxf(2.5, height*1.1)
		cam.look_at_from_position(actor.position + facing * Vector3(0,1.55,range_z), focus)
		cam.make_current()
		if WorldFx.current:
			WorldFx.current.time = 0.
		for i in 75:
			await process_frame
		level.process_mode = Node.PROCESS_MODE_DISABLED
		if mode == "wave":
			lamp.visible = true
			await _wave(facing)
			break
		if mode == "lamp":
			for d: float in [1., 2.5, 6.]:
				var lift := minf(d*.62, 1.55-.52*height)
				var above := facing * Vector3(0, lift, sqrt(d*d - lift*lift))
				cam.look_at_from_position(focus + above, focus)
				var query := PhysicsRayQueryParameters3D.create(cam.position, cam.position - cam.basis.z * near, Layers.WORLD)
				var obstruction := cam.get_world_3d().direct_space_state.intersect_ray(query)
				lamp.light_energy = 5.5 * (lerpf(.22, 1., cam.position.distance_to(obstruction.position)/near) if obstruction else 1.)
				for turn: int in [0, 40, 90, 180]:
					actor.rotation_degrees.y = 180 + site[4] + turn
					for on in [false, true]:
						lamp.visible = on
						await _save("lamp_%s_%03d_%d" % [str(d), turn, int(on)])
			break
		var wall := PhysicsRayQueryParameters3D.create(cam.position, cam.position - cam.basis.z * near, Layers.WORLD)
		var hit := cam.get_world_3d().direct_space_state.intersect_ray(wall)
		lamp.light_energy = 5.5 * (lerpf(.22, 1., cam.position.distance_to(hit.position)/near) if hit else 1.)
		for on in [false, true]:
			lamp.visible = on
			if mode != "bench":
				await _save(site[0] + ("_lit" if on else "_dark"))
		if mode == "six":
			break
		if mode == "sheet":
			level.process_mode = Node.PROCESS_MODE_INHERIT
			continue
		var group := Node3D.new()
		root.add_child(group)
		var count := 5 if height < .85 else 3
		for i in count - 1:
			var copy := _subject()
			group.add_child(copy)
			copy.transform = actor.transform
			copy.position += facing * Vector3((1 if i%2 else -1) * (1.15 + .18*i), 0, -.42 - .53*i)
			var anim: AnimationPlayer = copy.find_children("*", "AnimationPlayer", true, false)[0]
			anim.play("run")
			anim.seek(.11*i, true)
			anim.pause()
		await _measure("%s_%dx" % [site[0], count], true)
		group.queue_free()
		level.process_mode = Node.PROCESS_MODE_INHERIT

# Ten full enemy instances, two per shell. On the original build the same
# positions use the base mesh. Suppress AI and translation for repeatability.
func _wave(facing: Basis) -> void:
	var start := actor.position
	actor.hide()
	var parent := Node3D.new()
	root.add_child(parent)
	var rows := [Vector2(-.81,1.23),Vector2(.81,1.23),
		Vector2(-2.10,0.),Vector2(-.70,0.),Vector2(.70,0.),Vector2(2.10,0.),
		Vector2(-2.58,-1.34),Vector2(-1.13,-1.34),Vector2(1.13,-1.34),Vector2(2.58,-1.34)]
	var wardrobe := "res://enemies/creature_looks.gd"
	var looks: Script = load(wardrobe) if ResourceLoader.exists(wardrobe) else null
	var names := ["","packing","half","bellows","kiln"]
	var crowd := []
	var enemy: PackedScene = load("res://enemies/skitter.tscn")
	cam.look_at_from_position(start + facing * Vector3(0,1.64,3.35), start + Vector3.UP*.29)
	for i in rows.size():
		var offset: Vector2 = rows[i]
		var e = enemy.instantiate()
		var model: Object = e.model
		if looks:
			var label: String = names[i % names.size()]
			var choice: int = looks.named(&"skitter",label) if label else -1
			if label and choice == -1:
				push_error("Missing shell " + label)
				quit(1)
				return
			model.set("look",choice)
		e.position = start + facing * Vector3(offset.x,0.,offset.y)
		e.rotation.y = facing.get_euler().y+PI+deg_to_rad((-1 if i%2 else 1)*(14+8*(i%4)))
		parent.add_child(e)
		e.set_physics_process(false)
		e.agent.avoidance_enabled = false
		e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		e.model.player.play("run")
		e.model.player.seek(e.model.length("run")*float(i)/rows.size(),true)
		crowd.append(e)
	for i in 24:
		await physics_frame
	await _save("wave")
	RenderingServer.render_loop_enabled = false
	_quiet()
	var times: Array[float] = []
	for i in 300:
		await physics_frame
		for e in crowd:
			e.model.move(3.2,1./60)
		RenderingServer.force_draw(false,1./60)
		if i >= 60:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	times.sort()
	if OS.has_environment("CREATURE_QUIET_GPU"):
		print("Other GPU renders after ", _busy())
	print("WAVE 10 median %.3f p95 %.3f max %.3f ms | %d draws | texture %.2f MiB | video %.2f MiB" %
		[times[120],times[228],times.back(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.])
	RenderingServer.render_loop_enabled = true
	parent.queue_free()
