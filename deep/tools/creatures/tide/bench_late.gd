extends Node
# LATER. Isolate the cost of each finish, including Godot's distance LODs.
# Run both alternatives at the same frame of the same six run cycles.
var camera:=Camera3D.new()
var actors: Array[Enemy]=[]
var port: RID

func line(trade: String, cuts: Array) -> void:
	for i in cuts.size():
		var e:=Host.new()
		e.model.look=EnemyModel.Looks.named(&"host","plain" if trade=="original" else trade+str(cuts[i]))
		assert(e.model.look>=0)
		add_child(e)
		e.set_physics_process(false)
		e.agent.avoidance_enabled=false
		e.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		e.rotation.y=PI
		e.position=Vector3((i-2.5)*1.08,0,0)
		e.model.move(0,1./60.)
		e.model.player.play("run")
		e.model.player.seek(e.model.length("run")*(i+.1)/6.,true)
		e.model.player.pause()
		actors.append(e)
	for f in 20:
		await get_tree().process_frame
		RenderingServer.force_draw(false,1./60.)
	print("LATER memory MiB ",trade," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.)

func profile(trade: String, cuts: Array) -> void:
	await line("",cuts)
	await line(trade,cuts)
	for distance in [6.,10.,25.]:
		camera.position=Vector3(0,1.1,distance)
		camera.force_update_transform()
		for f in 12:
			await get_tree().process_frame
			RenderingServer.force_draw(false,1./60.)
		for group in [0,1,1,0,1,0,0,1]:
			for i in actors.size():
				actors[i].visible=(i/6==group)
			for f in 20:
				RenderingServer.force_draw(false,1./60.)
			var times:Array[float]=[]
			for k in 48:
				RenderingServer.force_draw(false,1./60.)
				times.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
			times.sort()
			print("LATER bench ",trade," ",distance," ",group," ",times[24]," ",times[45]," ",times[47]," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for e in actors:
		e.free()
	actors.clear()
	for f in 15:
		await get_tree().process_frame
		RenderingServer.force_draw(false,1./60.)

func run() -> void:
	Settings.volatile=true
	Settings.put(&"quality",2)
	Settings.put(&"resolution",1.)
	Settings.put(&"vsync",false)
	RenderingServer.render_loop_enabled=false
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	port=get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port,true)
	var args:=OS.get_cmdline_user_args()
	if args.size()>1:
		await room(args[1])
	camera.fov=57
	camera.make_current()
	var sun:=DirectionalLight3D.new()
	sun.rotation=Vector3(-.6,-.2,0.)
	sun.shadow_enabled=true
	add_child(sun)
	var lamp:=SpotLight3D.new()
	lamp.spot_range=16.
	lamp.light_energy=5.5
	camera.add_child(lamp)
	assert(get_tree().root.size==Vector2i(3840,2160))
	await profile("storm",[5,10,3,8,4,2])
	await profile("stamp",[5,4,8,3,2,6])

# Render all four sets through the same level, light and engine. The original
# is held under the source path only while its own six instances are mounted.
func room(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var scene: Level=load("res://levels/l1_station/l1_station.tscn").instantiate()
	scene.intro_cutscene=&""
	get_tree().root.add_child(scene)
	scene.player.invulnerable=true
	scene.hud.visible=false
	scene.player.view.lamp_on=false
	scene.player.global_position=Vector3(1.4,.08,-6.2)
	var lamp: SpotLight3D=scene.player.view.lamp.duplicate()
	camera.add_child(lamp)
	lamp.visible=true
	camera.make_current()
	camera.fov=65
	var mark:=Vector3(2,0,-31.35)
	camera.global_position=mark+Vector3(0,1.5,6.)
	var source:="res://models/creatures/host.glb"
	var installed:=load(source) as PackedScene
	var original:=load("res://tide_donors/host.glb") as PackedScene
	assert(original and installed!=original)
	original.take_over_path(source)
	assert(load(source)==original)
	var cuts:=[5,4,8,3,2,5]
	await line("original",cuts)
	installed.take_over_path(source)
	for trade in ["","storm","stamp"]:
		await line(trade,cuts)
	for i in actors.size():
		actors[i].position=mark+Vector3((i%6-2.5)*.94,0,0)
		actors[i].visible=i<6
	var sets:=["original","crew","storm","stamp"]
	for d in [6.,4.8,3.6]:
		camera.make_current()
		var target:=mark+Vector3.UP*1.09
		camera.look_at_from_position(target+Vector3(0,.45,d),target)
		camera.force_update_transform()
		for f in 32:
			await get_tree().process_frame
			RenderingServer.force_draw(false,1./60.)
		assert(get_viewport().get_camera_3d()==camera)
		for k in 100:
			RenderingServer.force_draw(false,1./60.)
		# Balance order and the previous set, changing displayed geometry only.
		for first in [0,1,2,3]:
			for offset in [0,1,3,2]:
				var group:int=(first+offset)%4
				for i in actors.size():
					actors[i].visible=(i/6==group)
				for f in 24:
					RenderingServer.force_draw(false,1./60.)
				if first==0:
					var path:=folder.path_join("%s_%s.jpg"%[sets[group],d])
					assert(get_tree().root.get_texture().get_image().save_jpg(path,.95)==OK)
				var times:Array[float]=[]
				for k in 48:
					RenderingServer.force_draw(false,1./60.)
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				times.sort()
				print("LATER room ",d," ",sets[group]," ",times[24]," ",times[45]," ",times[-1]," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for e in actors:
		e.free()
	actors.clear()
	lamp.free()
	scene.queue_free()
	for f in 18:
		await get_tree().process_frame
		RenderingServer.force_draw(false,1./60.)
