extends Node3D
# Alternate both generations in the same shot without touching the pose or ticking AI.
var camera := Camera3D.new()
var folder: String
var mode: String
var actor: HeightsHaldie
var puppet: HeightsHaldieModel
var lamp: SpotLight3D
var pieces: Array[Array] = []
var viewport: RID
var level: Level

func run() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	mode = args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	seed(122)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"vsync", false)
	RenderingServer.render_loop_enabled = false
	viewport = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	if mode == "induction":
		await _induction()
		return
	level = load("res://levels/heights/heights.tscn").instantiate()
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
	for i in 12:
		await get_tree().physics_frame
	actor = level.get_node("Play/FightParade/Haldie")
	actor.set_physics_process(false)
	actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	actor.riding = false
	actor.show()
	puppet = actor.puppet()
	for m: MeshInstance3D in puppet.root.find_children("*", "MeshInstance3D", true, false):
		var key := String(puppet._parts.pieces.find_key(m.mesh))
		if key == "h_flywheel":
			continue
		var old := HeightsParts.part(actor, key)
		var legacy := old.get_child(0)
		legacy.reparent(m.get_parent(),false)
		old.free()
		pieces.append([legacy,m])
	_switch(true)
	print("VIEW ",get_viewport().size," scale ",get_viewport().scaling_3d_scale," fov ",camera.fov," ",RenderingServer.get_video_adapter_name())
	_pose(1)
	_camera(Vector3(-11,0,0),6,0)
	for i in 24:
		await get_tree().process_frame
		_draw()
	var sky: HeightsSky = get_tree().get_first_node_in_group(&"heights_sky")
	match mode:
		"comparison":
			await _parade()
			await _survey(sky)
			await _studio()
		"studio":
			await _studio()
		"survey":
			await _survey(sky)
		"bench":
			sky.to(HeightsSky.PARADE,0.0)
			sky._apply()
			lamp.show()
			await _bench()
		"live":
			await _live(sky)
		_:
			await _parade()

func _switch(current: bool) -> void:
	for pair in pieces:
		pair[0].visible = not current
		pair[1].visible = current
	if puppet:
		puppet.flywheel.visible = current

func _draw(n := 1) -> void:
	for i in n:
		RenderingServer.force_draw(false, 1.0/60)

func _pair(label: String) -> void:
	if actor:
		actor.reset_physics_interpolation()
	camera.force_update_transform()
	await get_tree().process_frame
	for current: bool in [false,true]:
		_switch(current)
		_draw(4)
		var image := get_viewport().get_texture().get_image()
		var file := folder.path_join(label + ("_new.jpg" if current else "_old.jpg"))
		image.save_jpg(file, .95)
	print("SHOT ",label)

func _pose(phase: int, vent := false, clip := &"idle", t := 0.0) -> void:
	actor.phase = phase
	actor.open = 3.6 if vent else 0.0
	puppet.hatch_open = float(vent)
	puppet._clock = 1.0
	puppet._start(clip)
	puppet._t = t
	puppet._advance(0.0)
	puppet.drill.rotation.y = -0.45
	puppet._advance(0.0)

func _camera(at: Vector3, d: float, yaw: float, h := 2.2, direction := -PI/2) -> void:
	actor.global_position = at
	actor.global_rotation.y = direction + deg_to_rad(yaw)
	var from := at + Vector3.FORWARD.rotated(Vector3.UP,direction)*d + Vector3.UP*1.85
	camera.look_at_from_position(from, at + Vector3.UP*h)
	actor.reset_physics_interpolation()

func _parade() -> void:
	var sky: HeightsSky = get_tree().get_first_node_in_group(&"heights_sky")
	for stage: int in [2,3]:
		sky.to(stage,0.0)
		sky._apply()
		var label := "sun" if stage == 2 else "violet"
		lamp.visible = stage == 3
		_pose(1)
		for d: float in [2.0,6.0,15.0,25.0]:
			_camera(Vector3(-11,0,0),d,0)
			for i in 8:
				await get_tree().process_frame
				_draw()
			await _pair("%s_%s" % [label,d])
		if stage == 3:
			_camera(Vector3(-11,0,0),6,35)
			await _pair("quarter")
			_camera(Vector3(-11,0,0),6,90)
			await _pair("side")
			_camera(Vector3(-11,0,0),3,180,1.94)
			await _pair("shut")
			_pose(2,true)
			await _pair("engine")
			for stage_number in [1,2,3]:
				_pose(stage_number)
				_camera(Vector3(-11,0,0),3.65,-11,2.16)
				await _pair("state_%d" % stage_number)
			_pose(3)
			_camera(Vector3(-11,0,0),3,0,2.14)
			await _pair("damage")
			_camera(Vector3(-11,0,0),3,0,3.67)
			await _pair("bit")

func _survey(sky: HeightsSky) -> void:
	for row: Array in [["deck", Vector3(-11,0,0),-PI/2],["rail", Vector3(8,0,3.4),PI/2],["shed", Vector3(-24,0,1.8),-PI/2]]:
		for stage: int in [2,3]:
			sky.to(stage,0.0)
			sky._apply()
			_pose(1)
			for d: float in [1.0,2.5,6.0,15.0]:
				# For close inspection measure one metre from the face, outside the shell.
				for yaw: int in [0,45,90,180]:
					_camera(row[1],2.0 if d == 1 else d,yaw,2.18,row[2])
					for lit in 2:
						lamp.visible = bool(lit)
						await _pair("%s_%s_%s_%s_%s" % [row[0],stage,d,yaw,lit])

func _bench() -> void:
	for view: Array in [["front",6.0,0,false],["close",2.5,37,false],["rear",4.0,180,true],["far",15.0,0,false]]:
		_camera(Vector3(-11,0,0),view[1],view[2])
		_pose(2,view[3])
		await get_tree().process_frame
		await _time_view(view[0],view[3])

func _time_view(label: String, vent: bool) -> void:
	for current: bool in [false,true,true,false]:
		if puppet:
			puppet._pace = 1.9
			puppet._walk = 0.0
			_pose(2,vent)
		_switch(current)
		var samples: Array[float] = []
		for i in 165:
			if puppet:
				puppet.move(1.9, 1.0/60)
			await get_tree().process_frame
			_draw()
			if i >= 94:
				samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		samples.sort()
		print("COST ",label," ",current," median ",samples[35]," p90 ",samples[63]," max ",samples.back()," VRAM ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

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
			_camera(Vector3(0,100,0),2.0 if d==1 else d,yaw,2.16,0)
			await _pair("studio_%s_%s" % [d,yaw])
			if yaw == 45:
				print("LOD ",d," ",RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	for clip: StringName in [&"walk",&"run",&"attack_a",&"attack_b",&"throw",&"charge",&"hit",&"death_a"]:
		var walk := clip in [&"walk",&"run"]
		var speed := (1.9 if clip == &"walk" else 3.7) if walk else 0.0
		puppet._walk = 0.0
		puppet._pace = speed
		_pose(3 if clip == &"death_a" else 1,clip == &"death_a",&"idle" if walk else clip)
		_camera(Vector3(0,100,0),6.8,34,2.6 if clip == &"attack_b" else 2.12,0)
		var duration := TAU/(speed*1.9) if walk else puppet.length(clip)
		for frame in 8:
			for i in 8:
				puppet._walk += duration/64 * speed * 1.9
				puppet._advance(duration/64)
			await _pair("%s_%s" % [clip,frame])

func _live(sky: HeightsSky) -> void:
	var parade: HeightsParade = level.get_node("Play/Parade")
	var player := level.player
	player.place(Transform3D(Basis.IDENTITY,Vector3(-4,0.1,2)))
	camera.hide()
	lamp.hide()
	player.view.camera.make_current()
	player.view.lamp_on = true
	actor.riding = true
	actor.set_physics_process(true)
	sky.to(HeightsSky.PARADE,0.0)
	parade._put(parade._curve.get_baked_length()-0.5)
	parade._seat()
	parade.start()
	var down := -1
	for i in 780:
		await get_tree().physics_frame
		var way := actor.to_global(Vector3(0,2.05,0))-player.view.global_position
		player.view.set_facing(atan2(-way.x,-way.z),atan2(way.y,Vector2(way.x,way.z).length()))
		if not actor.riding and down < 0:
			down = i
		if i in [100,200,228,250] or (down >= 0 and (i-down)%24 == 0):
			print("LIVE ",i," ",actor.riding," ",actor._fighting," ",puppet._clip," ",way.length())
			await _pair("live_%s" % i)
		if down >= 0 and i-down > 245:
			break

func _induction() -> void:
	var course: Induction = load("res://levels/induction/induction.tscn").instantiate()
	add_child(course)
	for i in 20:
		await get_tree().process_frame
	course.hud.hide()
	add_child(camera)
	camera.make_current()
	camera.fov = Settings.vertical_fov()
	var previous: Node = load("res://levels/induction/haldie.scn").instantiate()
	var guide: Node3D
	var mascot := preload("res://levels/induction/haldie.gd")
	for n in course.find_children("*","Node3D",true,false):
		if n.get_script() != mascot:
			continue
		if n.runs:
			guide = n
		n.set_process(false)
		for m: MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
			# Damp growth is separate scenery attached to a few of the statues.
			var part: Variant = n._parts.pieces.find_key(m.mesh)
			if part == null:
				continue
			var key := str(part).trim_prefix("h_")
			var old: MeshInstance3D = previous.get_node(key).duplicate()
			old.visibility_range_end = 60.0
			m.get_parent().add_child(old)
			pieces.append([old,m])
	previous.free()
	print("INDUCTION meshes ",pieces.size())
	for d: float in [2.5,6.0]:
		camera.look_at_from_position(guide.global_position + Vector3(-0.25,1.85,d),guide.global_position + Vector3.UP)
		await _pair("induction_%s" % d)
		await _time_view("induction_%s" % d,false)
