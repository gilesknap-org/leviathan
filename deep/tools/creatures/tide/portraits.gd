extends Node
# The lamp, fight room and eye line of the Station review, fixed for comparisons.
var centre_point := Vector3(2, 0, -31.35)
var heading := PI
var direction := Vector3.FORWARD.rotated(Vector3.UP, heading)
var camera := Camera3D.new()
var folder: String
var actors: Array[Enemy] = []
var lamp: SpotLight3D

func shot(label: String, steps := 12) -> void:
	for i in steps:
		RenderingServer.force_draw(false, 1.0/60.0)
	var image := get_tree().root.get_texture().get_image()
	assert(image.get_size() == Vector2i(3840,2160))
	assert(image.save_jpg(folder.path_join(label+".jpg"),.97) == OK)
	print("CAPTURE ",label)

func make_actor(id: String) -> Enemy:
	var e := Host.new()
	e.model.look = EnemyModel.Looks.named(&"host", id)
	add_child(e)
	e.set_physics_process(false)
	e.agent.avoidance_enabled = false
	e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	e.rotation.y = heading
	e.position = centre_point
	e.model.move(0,1.0/60)
	for item in e.model.wounds.surfaces:
		var tex: Texture2D = item.get_shader_parameter(&"base_map")
		print("DRESSED ", id, " ", item.resource_name," ",item.get_shader_parameter(&"garment_dye")," ", tex.resource_path if tex else "MISSING")
	return e

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[1]
	if args[2]=="common":
		centre_point=Vector3(-31,0,-29)
		heading=2.74889357189107
		direction=Vector3.FORWARD.rotated(Vector3.UP,heading)
		args.remove_at(2)
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.volatile = true
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.)
	Settings.put(&"vsync", false)
	RenderingServer.render_loop_enabled = false
	seed(127)
	add_child(camera)
	camera.fov=51
	var level: Level = load("res://levels/l1_station/l1_station.tscn").instantiate()
	level.intro_cutscene = &""
	get_tree().root.add_child(level)
	level.player.invulnerable = true
	level.hud.visible = false
	level.player.view.lamp_on = false
	lamp=level.player.view.lamp.duplicate()
	camera.add_child(lamp)
	lamp.visible=true
	camera.make_current()
	for i in 10:
		await get_tree().physics_frame
	print("CAMERA ",get_tree().root.size," scale ",get_tree().root.scaling_3d_scale)
	if args[2]=="beam":
		await near_lamp()
		lamp.visible=false
		await fight(level,Vector3(2,0,-31.42),["7","4","3","8"],"close")
		level.queue_free()
		await get_tree().process_frame
		return
	if args[2]=="bench":
		await bench(false)
		await bench(true)
		await bench(true)
		await bench(false)
		level.queue_free()
		await get_tree().process_frame
		return
	if args[2]=="fights":
		lamp.visible=false
		await fight(level,Vector3(2,0,-31.42),["7","4","3","8"],"canteen")
		await fight(level,Vector3(1.4,0,-12.15),["1","2","5","6","9","10"],"reception")
		level.queue_free()
		await get_tree().process_frame
		return
	for i in range(2,args.size()):
		var e:=make_actor(args[i])
		actors.append(e)
		e.hide()
	for i in actors.size():
		if folder.get_file().begins_with("row"):
			break
		var e:=actors[i]
		e.show()
		var id:=args[i+2]
		for d in [1.,2.5,6.]:
			var at:=centre_point+Vector3.UP*1.147
			camera.look_at_from_position(at+direction*d+Vector3.UP*.24,at)
			for yaw in [0,45]:
				e.rotation.y=heading+deg_to_rad(yaw)
				for f in 5:
					await get_tree().process_frame
				shot("%s_%s_%d" % [id,d,yaw])
		for angle in [0,38]:
			var face:=centre_point+Vector3.UP*1.655+direction*.12
			camera.look_at_from_position(face+direction+Vector3.UP*.03,face)
			e.rotation.y=heading+deg_to_rad(angle)
			for f in 5:
				await get_tree().process_frame
			shot("%s_face_%d"%[id,angle])
		e.hide()
	if actors.size()>1:
		for first in range(0,actors.size(),5):
			var n:=mini(5,actors.size()-first)
			var row_centre:=centre_point
			var centre:=row_centre+Vector3.UP*.99
			camera.fov=31
			camera.look_at_from_position(centre+direction*6+Vector3.UP*.46,centre)
			for i in n:
				var e:=actors[first+i]
				e.position=row_centre+camera.global_basis.x*((i-(n-1.)*.5)*1.05)
				e.rotation.y=heading
				e.show()
			for i in 14:
				await get_tree().process_frame
			shot("line_%s"%first,28)
			for i in n:
				actors[first+i].rotation.y=heading+PI
			for i in 14:
				await get_tree().process_frame
			shot("back_%s"%first,28)
			for e in actors:
				e.hide()
	for e in actors:
		e.free()
	level.queue_free()
	await get_tree().process_frame

# Same-room handover, first ten copies of one, then the ten named looks.
func bench(wardrobe: bool) -> void:
	var target:=centre_point+Vector3.UP*.98
	camera.fov=60
	camera.look_at_from_position(target+direction*5.8+Vector3.UP*1.15,target)
	for i in 10:
		var e:=make_actor(str(i+1) if wardrobe else "plain")
		actors.append(e)
		e.position=centre_point+camera.global_basis.x*((float(i%5)-2.+.41*(i/5))*1.12)-direction*(i/5)*1.36
		e.model.player.play("run")
		e.model.player.seek(e.model.length("run")*i/10.,true)
		e.model.player.pause()
	var port:=get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port,true)
	for f in 25:
		await get_tree().process_frame
		RenderingServer.force_draw(false,1./60.)
	shot("shift" if wardrobe else "plain",60)
	var times: Array[float]=[]
	for i in 160:
		RenderingServer.force_draw(false,1./60.)
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
	times.sort()
	print("BENCH ", "shift" if wardrobe else "plain"," median ",times[80]," p95 ",times[152]," video MiB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576., " texture MiB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576., " draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for e in actors:
		e.free()
	actors.clear()
	for i in 12:
		await get_tree().process_frame

# Two test encounters on existing navigation. Let the real enemies close on
# an invulnerable player and use the rivet gun through the usual input path.
func fight(level: Level, mark: Vector3, crew: Array, place: String) -> void:
	var player:=level.player
	player.global_position=mark+Vector3(0,.08,5.95)
	player.view.yaw=0.
	player.view.pitch=-.085
	player.rotation.y=0.
	player.view.lamp_on=true
	player.view.camera.make_current()
	player.reset_physics_interpolation()
	Game.loadout.weapons.assign([&"spanner",&"rivet_gun"])
	Game.loadout.loaded={rivet_gun=16}
	player.arsenal.select(&"rivet_gun")
	for i in 42:
		await get_tree().physics_frame
	for i in crew.size():
		var actor:=Host.new()
		actor.model.look=EnemyModel.Looks.named(&"host",crew[i])
		actor.rotation.y=PI
		actor.position=mark+Vector3((i-(crew.size()-1.)*.5)*.94,.035,.48*(i%2))
		add_child(actor)
		actors.append(actor)
		actor.alert(player.global_position,false)
	var port:=get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port,true)
	var gpu: Array[float]=[]
	for t in 220:
		await get_tree().physics_frame
		RenderingServer.force_draw(false,1./60.)
		if t>=20:
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
		if t in [54,83,111,159,187,210]:
			var aim:=actors[crew.size()/2]
			if is_instance_valid(aim) and aim.alive:
				var delta:Vector3=aim.global_position+Vector3.UP*1.22-player.view.aim_origin()
				player.view.yaw=atan2(-delta.x,-delta.z)
				player.view.pitch=clampf(atan2(delta.y,delta.length()),-.23,.15)
			Input.action_press(&"fire")
		if t in [58,87,115,163,191,214]:
			Input.action_release(&"fire")
		if t in [8,48,68,94,124,142,179,206,218] or (place=="close" and t in range(96,140,2)):
			print("ENGAGE ",place," frame ",t," left ",player.arsenal.loaded()," first ",actors[0].global_position," clip ",actors[0].model.player.current_animation)
			shot("%s_%03d"%[place,t],5)
	gpu.sort()
	print("FIGHT ",place," median ",gpu[100]," p95 ",gpu[190]," maximum ",gpu[-1]," frames ",gpu.size())
	for e in actors:
		if is_instance_valid(e):
			e.free()
	actors.clear()

# Compare the same posed worker through the original and portrait lighting paths.
func near_lamp() -> void:
	var actor:=make_actor("8")
	var spot:=centre_point+Vector3.UP*1.60+direction*.11
	var original: Shader=load("res://enemies/living.gdshader")
	var fitted: Shader=actor.model.wounds.surfaces[0].shader
	camera.fov=65
	for distance in [.65,1.,2.5]:
		camera.look_at_from_position(spot+direction*distance,spot)
		# The spot sits to the right and below the eye. Put the nearest
		# shoulder and the working eye in its centre, as in the fight.
		camera.translate_object_local(Vector3(-.20,.16,0))
		lamp.light_energy=5.5
		for frame in 12:
			await get_tree().process_frame
		for index in [0,1]:
			for mat: ShaderMaterial in actor.model.wounds.surfaces:
				var params:={}
				for param in original.get_shader_uniform_list():
					params[param.name]=mat.get_shader_parameter(param.name)
				mat.shader=fitted if index else original
				for key in params:
					mat.set_shader_parameter(key,params[key])
			shot("lamp_%s_%s"%[distance,index],32)
	for distance in [.68,1.,2.5]:
		var chest:=centre_point+Vector3.UP*1.31+direction*.135
		camera.look_at_from_position(chest+direction*distance,chest)
		camera.translate_object_local(Vector3(-.088,.085,0))
		for f in 10:
			await get_tree().process_frame
		shot("chest_%s"%distance,24)
	actor.free()
