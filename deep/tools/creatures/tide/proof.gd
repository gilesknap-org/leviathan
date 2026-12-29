extends SceneTree
# tools/run.sh render --disable-vsync --script "$PWD/tools/creatures/tide/proof.gd" -- host OUT [quick|studio|field|bench]
var cam := Camera3D.new()
var rid: RID
var kind: String
var folder: String
var trial := ""
var model: Node3D
var player: AnimationPlayer
var human := false
var mode: String
var pack: Array[Node3D] = []
var originals: Array[Node3D] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	kind = args[0]
	human = kind == "host"
	folder = args[1]
	mode = args[2] if args.size() > 2 else "all"
	trial = args[3] if args.size() > 3 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	var settings := root.get_node("Settings")
	settings.volatile = true
	settings.put(&"resolution", 1.0)
	Quality.set_tier(Quality.HIGH, self)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	root.add_child(cam)
	cam.make_current()
	cam.near = 0.035
	cam.far = 600
	model = _load_model()
	player = model.find_children("*","AnimationPlayer",true,false)[0]
	_pose("idle",0.0)
	await process_frame
	print("PROOF ",kind," ",root.size," ",root.scaling_3d_scale," ",Quality.tier," ",RenderingServer.get_video_adapter_name())
	if mode in ["all", "studio", "quick", "lod"]:
		await _studio()
	if mode in ["all", "field", "bench", "quick", "paired"]:
		await _field()
	quit()

func _load_model() -> Node3D:
	var item: Node3D
	var donor := "res://tide_donors/%s.glb" % kind
	if trial.is_empty() and folder.ends_with("_old") and ResourceLoader.exists(donor):
		item = (load(donor) as PackedScene).instantiate()
	elif trial.is_empty():
		item = load("res://enemies/creature_looks.gd").actor(kind,"plain")
		if not folder.ends_with("_old"):
			_living(item)
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		assert(doc.append_from_file(trial,state) == OK)
		item = doc.generate_scene(state) as Node3D
	root.add_child(item)
	item.process_mode = Node.PROCESS_MODE_DISABLED
	item.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return item

func _pose(clip: String, phase: float) -> void:
	player.play(clip)
	player.seek(player.current_animation_length*phase,true)
	player.advance(0)
	player.pause()

func _warm(count: int) -> void:
	for i in count:
		RenderingServer.force_draw(false,0.016)

func _snap(label: String, warm := 5) -> void:
	await process_frame
	_warm(warm)
	var im := root.get_texture().get_image()
	assert(im.get_size() == Vector2i(3840,2160))
	assert(im.save_jpg("%s/%s.jpg" % [folder,label],.96) == OK)
	print("FRAME ",label," primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func _light(stage: Node3D, pos: Vector3, colour: Color, power: float, shadow: bool) -> void:
	var key := DirectionalLight3D.new()
	stage.add_child(key)
	key.light_color = colour
	key.light_energy = power
	key.shadow_enabled = shadow
	key.directional_shadow_max_distance = 30
	key.look_at_from_position(pos,Vector3.ZERO)

func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var e := env.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("242b34")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b0bdca")
	e.ambient_light_energy = .45
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	stage.add_child(env)
	var floor_plane := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60,60)
	floor_plane.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("414750")
	floor_plane.material_override = paint
	stage.add_child(floor_plane)
	_light(stage,Vector3(3,4,-4),Color("ffeedb"),1.65,true)
	_light(stage,Vector3(-3,2,3),Color("cee6ff"),2.0,false)
	_light(stage,Vector3(-2,1,-4),Color("c5daff"),.48,false)
	await process_frame
	for dist: float in ([] if mode == "lod" else [1.,2.5,6.,10.,15.,25.]):
		for yaw: int in [0,40,90,180]:
			if dist in [10.,25.] and yaw != 40:
				continue
			if mode == "quick" and dist > 2.5:
				continue
			_set_camera(dist,yaw)
			await _snap("studio_%s_%s" % [dist,yaw],12)
	if mode not in ["quick","lod"]:
		_set_camera(3.55 if human else 3.0,54)
		cam.fov = 45 if human else 37
		for clip in ["walk","run","attack_a","hit","death_a","attack_b" if human else "leap"]:
			for f in 8:
				_pose(clip,f/(8.0 if clip in ["walk","run"] else 7.0))
				await _snap("%s_%s" % [clip,f])
	_pose("idle",0.0)
	stage.free()
	if mode in ["all","lod","quick"]:
		await _lod()
	await process_frame

func _set_camera(dist: float, yaw: int) -> void:
	var target := Vector3.UP * (.96 if human else .28)
	var angle := deg_to_rad(6. if human else 17.)
	cam.fov = 49 if human else 32
	if dist == 1.:
		target.y = 1.57 if human else .27
		target.z = -.10 if human else -.045
		cam.fov = 38 if human else 56
	cam.look_at_from_position(target+Vector3.FORWARD.rotated(Vector3.RIGHT,angle).rotated(Vector3.UP,-deg_to_rad(yaw))*dist,target)

func _bench(label: String) -> void:
	await process_frame
	RenderingServer.viewport_set_measure_render_time(rid,true)
	_warm(95)
	var samples: Array[float] = []
	for i in 71:
		RenderingServer.force_draw(false,.011)
		samples.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	samples.sort()
	var clock := []
	OS.execute("nvidia-smi",["--query-gpu=clocks.gr","--format=csv,noheader,nounits"],clock)
	print("BENCH %s %.3f ms p90 %.3f MHz %s MiB %.2f texture %.2f draws %s tris %s" % [label,samples[35],samples[63],
		str(clock[0]).strip_edges(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func _field() -> void:
	var level := (load("res://levels/l2_workings/l2_workings.tscn") as PackedScene).instantiate()
	level.set("intro_cutscene",&"")
	root.add_child(level)
	current_scene = level
	await process_frame
	cam.make_current()
	cam.fov = 74
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	var lamp := SpotLight3D.new()
	cam.add_child(lamp)
	lamp.position = Vector3(.16,-.14,-.05)
	lamp.light_color = Color("ffe9c8")
	lamp.light_energy = 5.5
	lamp.spot_range = 26
	lamp.spot_angle = 27
	lamp.spot_angle_attenuation = 1.4
	lamp.spot_attenuation = 1.1
	lamp.shadow_enabled = true
	lamp.shadow_bias = .04
	lamp.light_volumetric_fog_energy = .35
	for j in (0 if mode=="quick" else (3 if human else 6)):
		var m := _load_model()
		pack.append(m)
		var ap: AnimationPlayer = m.find_children("*","AnimationPlayer",true,false)[0]
		ap.play("run")
		ap.seek(ap.current_animation_length*(j+1)/7.,true)
		ap.pause()
	var settings := root.get_node("Settings")
	settings.put(&"resolution",1.)
	Quality.set_tier(Quality.HIGH,self)
	for view in [["yard",Vector3(0,0,33),Vector3.FORWARD],["haul",Vector3(30,0,16),Vector3(1,0,-.3).normalized()],["store",Vector3(-62,0,36),Vector3.LEFT]]:
		if mode=="quick" and view[0]!="yard":
			continue
		var here: Vector3 = view[1]
		var dir: Vector3 = view[2]
		var centre := here+dir*3.0
		model.global_position = centre
		model.look_at(here)
		model.rotate_y(.4)
		cam.look_at_from_position(here+Vector3.UP*1.65,centre+Vector3.UP*(1.0 if human else .3))
		if WorldFx.current:
			WorldFx.current.time = 0.0
		for j in pack.size():
			var m := pack[j]
			m.visible = false
			m.global_position = centre+dir*(.7+j*.65)+dir.cross(Vector3.UP)*(1.1+.36*j)*(-1 if j%2 else 1)
			m.look_at(here)
		for fx: WorldFx in level.find_children("*","WorldFx",true,false):
			fx._scan = 0
			for i in 200:
				await process_frame
				if i>3 and fx._fade>=1:
					break
				fx._fade_time = minf(fx._fade_time,.05)
			fx._share_shadows()
		for lit in [false,true]:
			lamp.visible = lit
			if mode not in ["bench","paired"]:
				await _snap(view[0]+("_lit" if lit else "_unlit"),30)
		if mode!="quick":
			for m in pack:
				m.visible = true
			if mode=="paired":
				await _paired(view[0])
			else:
				await _bench(view[0])
	# Compare the two riders at the same place in the yard under the same lamp.
	var donor := OS.get_environment("CREATURE_CACHE").path_join(kind+".glb")
	if mode in ["quick","all"] and FileAccess.file_exists(donor):
		for m in pack:
			m.visible = false
		var at := Vector3(0,0,27)
		var eye := Vector3(0,1.65,33)
		cam.look_at_from_position(eye,at+Vector3.UP*(1.0 if human else .3))
		model.global_position = at
		model.look_at(Vector3(0,0,33))
		model.rotate_y(.48)
		await _snap("six_new",36)
		trial = donor
		var old := _load_model()
		player = old.find_children("*","AnimationPlayer",true,false)[0]
		_pose("idle",0.0)
		old.global_transform = model.global_transform
		model.visible = false
		await _snap("six_old",36)

# Count the model alone, excluding shadow passes, with the game's own LOD threshold.
func _lod() -> void:
	var high := root.mesh_lod_threshold
	for dist in [2.5,10.0,25.0,50.0]:
		_set_camera(dist,40)
		cam.fov = 74
		var counts := []
		for threshold in [0.0,high]:
			root.mesh_lod_threshold = threshold
			for i in 4:
				await process_frame
			counts.append(RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		print("LOD ",kind," ",dist,"m full/high ",counts)

# Interleave full packs at fixed transforms, after level streaming and shader warmup.
func _paired(place: String) -> void:
	var current := [model]+pack
	if originals.is_empty():
		var source: PackedScene = load("res://tide_donors/%s.glb" % kind)
		for j in current.size():
			var m := source.instantiate() as Node3D
			root.add_child(m)
			m.process_mode = Node.PROCESS_MODE_DISABLED
			m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			var ap: AnimationPlayer = m.find_children("*","AnimationPlayer",true,false)[0]
			ap.play("idle" if j==0 else "run")
			ap.seek(ap.current_animation_length*j/7.,true)
			ap.advance(0)
			ap.pause()
			m.hide()
			originals.append(m)
	for j in current.size():
		originals[j].global_transform = current[j].global_transform
	await process_frame
	var last := current_scene.process_mode
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	# Both batches remain resident for this timing comparison.
	for flip in [false,true,true,false]:
		for j in current.size():
			originals[j].visible = not flip
			current[j].visible = flip
		await _bench(place+("_new" if flip else "_old"))
	for j in current.size():
		originals[j].hide()
		current[j].show()
	current_scene.process_mode = last

func _living(item: Node3D) -> void:
	# Match EnemyModel._own_light for a pose held still. The full simulation,
	# including wounds and foot placement, is covered by creature_film.gd.
	var copies := {}
	for mesh: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if not paint:
				continue
			if not copies.has(paint):
				var skin: ShaderMaterial = load("res://enemies/living_material.gd").from_paint(paint,false)
				copies[paint] = skin
				print("MASK ",paint.resource_name," ",skin.get_shader_parameter(&"mapped"))
			mesh.set_surface_override_material(i,copies[paint])
