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
	if args[2]=="bench":
		await bench(false)
		await bench(true)
		await bench(true)
		await bench(false)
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
