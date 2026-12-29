extends SceneTree
# tools/run.sh render --disable-vsync --script "$PWD/tools/creatures/listening/proof.gd" -- plain OUT [quick|all|paired]
var cam := Camera3D.new()
var rid: RID
var kind: String
var folder: String
var model: Node3D
var player: AnimationPlayer
var choice: String
var mode: String
var pack: Array[Node3D] = []
var originals: Array[Node3D] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	kind = args[3] if args.size() > 3 else "stalker"
	choice = args[0]
	folder = args[1]
	mode = args[2] if args.size() > 2 else "all"
	DirAccess.make_dir_recursive_absolute(folder)
	var settings := root.get_node("Settings")
	settings.volatile = true
	settings.put(&"resolution", 1.0)
	Quality.set_tier(int(args[4]) if args.size()>4 else Quality.HIGH, self)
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
	if mode in ["all", "studio", "quick", "lod", "edge"]:
		await _studio()
	if mode in ["all", "field", "quick", "paired", "long", "six", "light", "pair", "contrast", "turn"]:
		await _field()
	if mode in ["court","garden"]:
		await _peaceful()
	quit()

func _load_model() -> Node3D:
	var item: Node3D
	var donor := "res://listening_donor/%s.glb" % kind
	if choice == "old":
		item = (load(donor) as PackedScene).instantiate()
	elif mode=="garden":
		item = (load("res://models/creatures/warden.glb") as PackedScene).instantiate()
	else:
		item = load("res://enemies/creature_looks.gd").actor(kind,choice)
	if mode=="garden":
		load("res://levels/garden/garden_life.gd").lift(item,.75)
	else:
		_living(item)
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
	if mode=="edge":
		# The plated foreleg covers much of this face in the room. A separate
		# inspection of the actual insert shows the extent of window wear.
		for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if mesh.name not in [&"skirt",&"body__wear__ground"]:
				mesh.hide()
		cam.fov = 44
		cam.look_at_from_position(Vector3(.75,.71,-1.38),Vector3(.27,.91,-.46))
		await _snap("insert",12)
		stage.free()
		return
	for dist: float in ([] if mode == "lod" else [1.,2.5,6.,10.,15.,25.]):
		for yaw: int in [0,40,90,180]:
			if dist in [10.,25.] and yaw != 40:
				continue
			if mode == "quick" and (dist != 2.5 or yaw == 180):
				continue
			_set_camera(dist,yaw)
			await _snap("studio_%s_%s" % [dist,yaw],12)
	if mode not in ["quick","lod"]:
		_set_camera(3.45,54)
		cam.fov = 58 if kind=="warden" else 54
		cam.look_at(Vector3(0,1.28,0))
		for clip in ["walk","run","attack_a","attack_b","hit","death_a","bow" if kind=="warden" else "listen"]:
			for f in 8:
				_pose(clip,f/(8.0 if clip in ["walk","run"] else 7.0))
				await _snap("%s_%s" % [clip,f])
	_pose("idle",0.0)
	stage.free()
	if mode in ["all","lod"]:
		await _lod()
	await process_frame

func _set_camera(dist: float, yaw: int) -> void:
	var target := Vector3(0,1.21 if kind=="warden" else .79,-.13)
	var angle := deg_to_rad(12.)
	cam.fov = 71 if kind=="warden" else 59
	if dist == 1.:
		# A metre from the near shell, clear of the protruding head.
		dist += 1.1 if yaw in [0,180] else (.88 if kind=="warden" else .48)
		target.y = 1.36
		cam.fov = 76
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
	var running := []
	OS.execute("pgrep",["-x","godot"],running)
	print("RENDERERS ",str(running[0]).strip_edges().replace("\n",",")," self ",OS.get_process_id())
	var clock := []
	OS.execute("nvidia-smi",["--query-gpu=clocks.gr","--format=csv,noheader,nounits"],clock)
	print("BENCH %s %.3f ms p90 %.3f MHz %s MiB %.2f texture %.2f draws %s tris %s" % [label,samples[35],samples[63],
		str(clock[0]).strip_edges(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func _field() -> void:
	var level := (load("res://levels/l3_cisterns/l3_cisterns.tscn") as PackedScene).instantiate()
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
	for e in level.get_node("Play").find_children("*","Enemy",true,false):
		e.hide()
	for j in (1 if mode=="paired" else 0):
		var m := _load_model()
		pack.append(m)
		var ap: AnimationPlayer = m.find_children("*","AnimationPlayer",true,false)[0]
		ap.play("run")
		ap.seek(ap.current_animation_length*(j+1)/7.,true)
		ap.pause()
	var settings := root.get_node("Settings")
	settings.put(&"resolution",1.)
	Quality.set_tier(Quality.tier,self)
	var lake := ["lake",Vector3(-26,23.23546,100),Vector3(-.92387953,0,.38268343),.86]
	var views := [["nave",Vector3(43,3.389297,3.4),Vector3.FORWARD,.38],
		["loft",Vector3(33,11.00367,-34.4),Vector3.RIGHT,-.65],lake]
	if kind=="warden":
		views = [["terrace",Vector3(-9,17.78336,-22.4),Vector3(-1,0,1).normalized(),.44],
			["stair",Vector3(-29.6,22.8649,-.5),Vector3.BACK.rotated(Vector3.UP,-.39),.95],lake]
	var aim := 1.22 if kind=="warden" else .87
	for view in views:
		if mode=="turn" and view[0]!="stair":
			continue
		if choice=="fifth":
			# Both inserts share one material and follow the same hinge.
			for item in [model]+pack:
				item.find_child("body__sand__left",true,false).visible = view[0]=="loft"
				item.find_child("body__sand__right",true,false).visible = view[0]!="loft"
		var centre: Vector3 = view[1]
		var dir: Vector3 = view[2]
		print("MARK ",view[0]," ",centre," ",dir)
		var here := centre-dir*6.0
		model.global_position = centre
		model.look_at(here)
		model.rotate_y(view[3])
		cam.look_at_from_position(here+Vector3.UP*1.65,centre+Vector3.UP*aim)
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
		if mode=="turn":
			lamp.show()
			await _turn(centre,dir,lamp)
			continue
		if mode=="contrast":
			await _contrast(view[0],centre,dir,lamp)
			continue
		for dist: float in ([6.] if mode=="paired" else [1.,2.5,6.,15.]):
			if (mode=="pair" and dist not in [6.,15.]) or (mode=="long" and dist!=15.) or (mode=="six" and dist!=6.):
				continue
			var focus := centre
			if dist==1.:
				# A metre off the near shell, not inside the crown.
				focus -= dir*(.92 if kind=="warden" else .76)
			var axis := _axis(view[0],dir,dist)
			cam.look_at_from_position(focus-axis*dist+Vector3.UP*1.65,centre+Vector3.UP*(1.25 if dist==1. else aim))
			for lit in [false,true]:
				lamp.visible = lit
				if mode!="paired":
					await _snap("%s_%s_%s" % [view[0],dist,"lit" if lit else "unlit"],12)
		if mode=="paired":
			for m in pack:
				m.visible = true
			await _paired(view[0])
		if mode in ["all","six","quick","field","light","pair"]:
			model.global_position = centre
			model.look_at(here)
			model.rotate_y(view[3])
			var clip := "bow" if kind=="warden" else "listen"
			_pose(clip,.45 if kind=="warden" else .78/3.2)
			for dist in ([6.,15.,2.5] if mode in ["pair","all","quick"] else [6.,2.5]):
				cam.look_at_from_position(centre-_axis(view[0],dir,dist)*dist+Vector3.UP*1.65,centre+Vector3.UP*1.33)
				await _snap("%s_%s_%s"%[view[0],clip,dist],10)
			if mode in ["all","field"] and kind=="warden" and view[0]=="stair":
				await _turn(centre,dir,lamp)
			if mode in ["all","field"] and kind=="stalker":
				for mark in [["attack_a",.44],["attack_a",.82],["attack_b",1.14]]:
					_pose(mark[0],mark[1]/(1.467 if mark[0]=="attack_a" else 2.0))
					await _snap("%s_cut_%s"%[view[0],mark[1]],10)
			_pose("idle",0.0)

func _turn(centre: Vector3,dir: Vector3,lamp: SpotLight3D) -> void:
	_pose("idle",0.0)
	var here := centre-dir*6.
	model.look_at(here)
	model.rotate_y(.56)
	cam.look_at_from_position(centre-dir*1.91+Vector3.UP*1.08,centre+Vector3.UP*1.1)
	await _snap("window_edge",12)
	# Inspect the worn side as it turns past the stair, at eye height.
	cam.look_at_from_position(here+Vector3.UP*1.65,centre+Vector3.UP*1.22)
	for angle in [.19,.42,.65,.95]:
		model.look_at(here)
		model.rotate_y(angle)
		lamp.show()
		await _snap("window_6_%s" % angle,12)
		lamp.hide()
		await _snap("window_dark_6_%s" % angle,12)
	lamp.show()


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
		var source: PackedScene = load("res://listening_donor/%s.glb" % kind)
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
			_living(m)
			originals.append(m)
	for j in current.size():
		originals[j].global_transform = current[j].global_transform
	await process_frame
	var last := current_scene.process_mode
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	# Settle streaming and occlusion before counting either version.
	for tick in 32:
		await process_frame
	_warm(128)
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
				var skin: ShaderMaterial = load("res://enemies/living_material.gd").from_paint(paint,true)
				if kind=="warden" and paint.emission_enabled:
					var flow := ShaderMaterial.new()
					flow.shader = load("res://enemies/flow.gdshader")
					flow.set_shader_parameter(&"light",paint.emission_texture)
					flow.set_shader_parameter(&"power",paint.emission_energy_multiplier*5.0)
					skin.next_pass = flow
					skin.set_shader_parameter(&"energy",paint.emission_energy_multiplier*.5)
				copies[paint] = skin
				print("MASK ",paint.resource_name," ",skin.get_shader_parameter(&"mapped"))
			mesh.set_surface_override_material(i,copies[paint])


func _axis(place: String, dir: Vector3, distance: float) -> Vector3:
	if distance==15.:
		if place=="stair":
			return Vector3.BACK.rotated(Vector3.UP,.94)
		if place=="nave":
			return dir.rotated(Vector3.UP,.32)
		if place=="loft":
			return dir.rotated(Vector3.UP,-.38)
	return dir

# The same camera, fog and animation samples at every quality tier.
func _contrast(place: String, centre: Vector3, dir: Vector3, lamp: SpotLight3D) -> void:
	var saved := choice
	choice = "old"
	var donor := _load_model()
	donor.global_transform = model.global_transform
	donor.hide()
	var old_player: AnimationPlayer = donor.find_children("*","AnimationPlayer",true,false)[0]
	old_player.play("idle")
	old_player.seek(0.,true)
	old_player.advance(0)
	old_player.pause()
	choice = saved
	lamp.hide()
	for tier in [Quality.LOW, Quality.MEDIUM, Quality.HIGH, Quality.ULTRA]:
		Quality.set_tier(tier,self)
		for actor in [donor,model]:
			for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
				var mat := mesh.get_active_material(0) as ShaderMaterial
				mat.set_shader_parameter(&"detail",float(tier>0))
		for dist in [6.,15.]:
			var axis := _axis(place,dir,dist)
			if choice=="fifth" and dist==15.0 and place=="nave":
				axis = dir.rotated(Vector3.UP,.52)
			if choice=="fifth" and dist==15.0 and place=="loft":
				axis = dir.rotated(Vector3.UP,-.23)
			cam.look_at_from_position(centre-axis*dist+Vector3.UP*1.65,centre+Vector3.UP*.87)
			for fresh in [false,true]:
				donor.visible = not fresh
				model.visible = fresh
				# Rebuild occlusion history after swaps and moving past a pillar.
				for tick in 8:
					await process_frame
				await _snap("%s_%s_%s_%s" % [place,tier,dist,"new" if fresh else "old"],14)
	Quality.set_tier(Quality.HIGH,self)
	donor.free()

# In the court use the nearest adult's bow mark. The meadow loads the bare
# model with the same material lift as GardenGrazer, without enemy equipment.
func _peaceful() -> void:
	var garden := mode=="garden"
	var level_id := "garden" if garden else "l4_fever"
	var level := (load("res://levels/%s/%s.tscn" % [level_id,level_id]) as PackedScene).instantiate()
	level.set("intro_cutscene",&"")
	root.add_child(level)
	current_scene = level
	await process_frame
	cam.make_current()
	for layer: CanvasLayer in root.find_children("*","CanvasLayer",true,false):
		layer.hide()
	for e in level.find_children("*","Enemy",true,false):
		e.hide()
	var spot := Vector3(-2.2,9.55,70.6)
	if garden:
		await physics_frame
		var life := load("res://levels/garden/garden_life.gd")
		spot = life.HERD[0][0]
		var hit: Dictionary = life.floor_under(level,spot,12.)
		if hit:
			spot = hit.position
		for g: Node3D in level.find_children("Grazer*","Node3D",true,false):
			g.hide()
		model.global_position = spot
		model.look_at(spot+Vector3(.77,0,.65))
		cam.fov = 60
		cam.look_at_from_position(spot+Vector3(2.86,2.84,-.49),spot+1.29*Vector3.UP)
	else:
		model.global_position = spot
		model.look_at(Vector3(0,9.55,74))
		cam.fov = 46
		cam.look_at_from_position(Vector3(1.05,11.21,74.42),Vector3(-1.7,10.9,70.9))
		var bounce := OmniLight3D.new()
		level.add_child(bounce)
		bounce.global_position = Vector3(-2,10.45,73)
		bounce.light_color = Color("bfe6ff")
		bounce.light_energy = .6
		bounce.omni_range = 4.
	for fx: WorldFx in level.find_children("*","WorldFx",true,false):
		fx._scan = 0
		for i in 100:
			await process_frame
			if i>3 and fx._fade>=1:
				break
			fx._fade_time = minf(fx._fade_time,.05)
		fx._share_shadows()
	await _snap(mode+"_idle",15)
	_pose("bow",.45)
	await _snap(mode+"_bow",15)
