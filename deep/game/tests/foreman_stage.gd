extends Node3D
# Two sets of nine surfaces on one skeleton. No advancing the room or changing the
# exposure, modifiers, pose or cutscene clock between the members of a pair.
var camera := Camera3D.new()
var folder: String
var mode: String
var actor: Foreman
var lamp: SpotLight3D
var pieces: Array[Array] = []
var viewport: RID
var level: Level
var donor: PackedScene
var mask := 0
const MARK := Vector3(1.55,-35.96,-13.4)
const WALL := Vector3(0,-35.96,-20.2)
const PIT := Vector3(-1.8,-35.96,-9.9)

func run() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	mode = args[1]
	donor = load(args[2])
	DirAccess.make_dir_recursive_absolute(folder)
	seed(122)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"vsync", false)
	RenderingServer.render_loop_enabled = false
	viewport = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	Game.level_id = &"l2_workings"
	level = load("res://levels/l2_workings/l2_workings.tscn").instantiate()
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
	camera.make_current()
	camera.fov = Settings.vertical_fov()
	for i in 24:
		await get_tree().physics_frame
	actor = level.get_node("Play/FightForeman/Foreman0")
	# With the lift in the yard, the level counts anyone on the cutting floor as fallen.
	level.get_node("Play/Lift").load_state(1)
	level._rouse(level.get_node("Play/FightForeman"),true)
	actor.set_physics_process(false)
	actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	actor.show()
	_pair_meshes(actor.model.skeleton,true)
	print("VIEW ",get_viewport().size," scale ",get_viewport().scaling_3d_scale," fov ",camera.fov," ",RenderingServer.get_video_adapter_name())
	_pose(1)
	_camera(MARK,6,0)
	for i in 14:
		await get_tree().process_frame
		_draw()
	match mode:
		"comparison":
			await _round()
			await _survey()
			await _studio()
		"studio":
			await _studio()
		"survey":
			await _survey()
		"bench":
			await _bench()
		"live":
			await _live()
		"cut":
			await _scene()
		_:
			await _round()
			await _scene()

func _pair_meshes(sk: Skeleton3D, fighting: bool) -> void:
	pieces.clear()
	var old := donor.instantiate()
	var rigs := old.find_children("*","Skeleton3D",true,false)
	var source := rigs[0] as Skeleton3D
	for i in source.get_bone_count():
		assert(source.get_bone_name(i)==sk.get_bone_name(i))
		assert(source.get_bone_rest(i).is_equal_approx(sk.get_bone_rest(i)))
	for m: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		var n := sk.find_child(m.name,true,false)
		assert(n)
		m.owner = null
		m.reparent(sk,false)
		m.skeleton = m.get_path_to(sk)
		if fighting:
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, EnemyModel.LivingMaterial.from_paint(m.get_active_material(i),actor.blood == &"ichor"))
		pieces.append([m,n,actor.plates.find(n.name)])
	old.free()
	_switch(true)

func _switch(current: bool) -> void:
	for pair in pieces:
		var show_part := int(pair[2]) < 0 or not (mask & (1 << int(pair[2])))
		pair[0].visible = show_part and not current
		pair[1].visible = show_part and current

func _draw(n := 1) -> void:
	for i in n:
		RenderingServer.force_draw(false,1.0/60)

func _pair(label: String) -> void:
	actor.reset_physics_interpolation()
	camera.force_update_transform()
	await get_tree().process_frame
	for current: bool in [false,true]:
		_switch(current)
		_draw(4)
		var file := folder.path_join(label + ("_new.jpg" if current else "_old.jpg"))
		get_viewport().get_texture().get_image().save_jpg(file,.96)
	print("SHOT ",label)

func _pose(phase: int, losses := 0, clip := &"idle", time := 1.0) -> void:
	mask = losses
	actor.phase = phase
	var anim := actor.model.player
	anim.play(clip,0.0)
	anim.seek(time,true)
	anim.pause()
	actor.model.spin(0)

func _camera(at: Vector3,d: float,yaw: float,h := 2.0,direction := PI) -> void:
	actor.global_position = at
	actor.global_rotation.y = direction + deg_to_rad(yaw)
	var from := at + Vector3.FORWARD.rotated(Vector3.UP,direction)*d + Vector3.UP*1.85
	camera.look_at_from_position(from,at+Vector3.UP*h)
	actor.reset_physics_interpolation()

func _round() -> void:
	for key: String in ["amber","red"]:
		var spot := MARK if key=="amber" else WALL
		lamp.visible = key=="red"
		_pose(1)
		for d: float in [2.0,6.0,15.0]:
			_camera(spot,d,0,2.41 if d==2 else 1.96)
			await _pair("%s_%s" % [key,d])
	lamp.show()
	for yaw: int in [45,90,180,-90]:
		_camera(MARK,4.0,yaw)
		await _pair("turn_%s" % yaw)
	_pose(3,15)
	for yaw: int in [0,90,180,-90]:
		_camera(MARK,3.1,yaw,2.35)
		await _pair("open_%s" % yaw)
	for r: Array in [[1,0,&"attack_a",.92],[2,3,&"throw",2.02],[3,15,&"stagger",1.32]]:
		_pose(r[0],r[1],r[2],r[3])
		_camera(PIT,5.6,22)
		await _pair("phase_%s" % r[0])

func _survey() -> void:
	for row: Array in [["amber",MARK],["red",WALL],["pit",PIT]]:
		for d: float in [1.0,2.0,2.5,6.0,15.0]:
			_pose(1)
			for yaw: int in [0,45,90,180]:
				_camera(row[1],d,yaw,2.52 if d<2.5 else 2.0)
				for lit in 2:
					lamp.visible = bool(lit)
					await _pair("%s_%s_%s_%s" % [row[0],d,yaw,lit])
	for lost in 16:
		_pose(1+mini(2,lost/5),lost)
		for yaw: int in [49,229]:
			_camera(MARK,5.2,yaw)
			await _pair("loss_%s_%s" % [lost,yaw])

func _bench() -> void:
	lamp.show()
	for view: Array in [["front",6.0,0,0],["close",2.5,37,0],["rear",4.0,180,15],["far",15.0,0,0]]:
		_camera(MARK,view[1],view[2])
		_pose(2,view[3])
		await get_tree().process_frame
		for current: bool in [false,true,true,false]:
			_switch(current)
			var samples: Array[float] = []
			for i in 165:
				_pose(2,view[3],&"walk",fposmod(i/60.0,1.4))
				await get_tree().process_frame
				_draw()
				if i >= 94:
					samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			samples.sort()
			print("COST ",view[0]," ",current," median ",samples[35]," p90 ",samples[63]," max ",samples.back()," VRAM ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

func _live() -> void:
	assert(actor.phase == 1 and actor.health == actor.max_health)
	var player := level.player
	Game.set_flag(&"l2_met_foreman")
	player.place(Transform3D(Basis.IDENTITY,Vector3(1.4,-35.7,-4)))
	camera.hide()
	lamp.hide()
	player.view.camera.make_current()
	player.view.lamp_on = true
	actor.set_physics_process(true)
	level._meet_foreman()
	actor.dormant = false
	actor.model.freeze(false)
	actor.alert(player.global_position,true)
	for i in 570:
		await get_tree().physics_frame
		if i in [20,72,120,155,188,220,246,269,290,312,329,363,427,506]:
			print("LIVE ",i," ",actor.global_position," ",actor.phase," ",actor.model.player.current_animation)
			await _pair("live_%d" % i)
		if i in [145,330]:
			actor.take_hit(Hit.make(1700,&"melee",player,actor.aim_point(),Vector3.FORWARD))
		if i in [222,270,442,481]:
			actor.hooked(Hit.make(8,&"melee",player,actor.hook_point(),Vector3.FORWARD))
			mask=0
			for j in actor.plates.size():
				if actor.lost.has(actor.plates[j]):
					mask |= 1 << j

func _scene() -> void:
	mask=0
	camera.hide()
	lamp.hide()
	level.player.view.camera.make_current()
	Story.cutscene(&"cs_foreman")
	for i in 4:
		await get_tree().process_frame
	var scene: Node
	for candidate: Cutscene in get_tree().get_nodes_in_group(&"cutscene"):
		if candidate.id == &"cs_foreman" and candidate.playing():
			scene = candidate
	assert(scene and "_dunmore" in scene)
	_pair_meshes(scene._dunmore.skeleton,false)
	for t: float in [8.6,10.4,16.4,18.1,19.2,20.0,20.7,21.2,22.4]:
		while scene._time < t:
			await get_tree().process_frame
		print("SCENE ",t," ",scene.shot_name()," ",scene._time)
		_draw(6)
		await _pair("cut_%s" % t)
	while Story.in_cutscene:
		await get_tree().process_frame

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
	for spec: Array in [[Vector3(-36,-146,0),"fff1de",2.4],[Vector3(-27,47,0),"bddfff",1.7]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_color = Color(spec[1])
		sun.light_energy = spec[2]
		sun.shadow_enabled = true
		add_child(sun)
	Build.part(self, Build.block(Vector3(20,0.1,20),0.01), Build.paint("414b51",0.05,0.78)).position = Vector3(0,99.95,0)
	for d: float in [1.0,2.5,6.0,10.0,15.0,25.0]:
		_pose(1)
		for yaw: int in [0,45,90,180]:
			_camera(Vector3(0,100,0),d,yaw,2.45 if d==1 else 1.96,0)
			await _pair("studio_%s_%s" % [d,yaw])
			if yaw == 45:
				print("LOD ",d," ",RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	for clip: StringName in [&"walk",&"run",&"attack_a",&"attack_b",&"throw",&"charge_loop",&"stagger",&"hit",&"death_a"]:
		# Follow Charger when Godot has stripped the loop suffix on import.
		var played := &"charge" if clip == &"charge_loop" and not actor.model.has_clip(clip) else clip
		assert(actor.model.has_clip(played))
		_camera(Vector3(0,100,0),6.6,34,2.08,0)
		for frame in 8:
			_pose(2,15 if clip==&"death_a" else 0,played,actor.model.length(played)*(frame+.5)/8)
			await _pair("%s_%s" % [clip,frame])
