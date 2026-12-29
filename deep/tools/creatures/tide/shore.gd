extends Node
# LATER. Place the two fitted work coats on the same spot as their regular cut.
var camera:=Camera3D.new()
var lamp: SpotLight3D
var level: Level
var folder: String
var mark: Vector3
var heading: float
var dir: Vector3
var trade: String

func render(label: String) -> void:
	for i in 8:
		await get_tree().process_frame
	for i in 18:
		RenderingServer.force_draw(false,1./60.)
	var im:=get_tree().root.get_texture().get_image()
	assert(im.get_size()==Vector2i(3840,2160))
	assert(im.save_jpg(folder.path_join(trade+"_"+label+".jpg"),.97)==OK)
	print("LATER ",trade," ",label," ",mark)

func model(id: String) -> Enemy:
	var worker:=Host.new()
	worker.model.look=EnemyModel.Looks.named(&"host",id)
	assert(worker.model.look>=0)
	add_child(worker)
	worker.set_physics_process(false)
	worker.agent.avoidance_enabled=false
	worker.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	worker.global_position=mark
	worker.rotation.y=heading
	worker.model.move(0,1./60.)
	worker.hide()
	return worker

func view(distance: float, height: float, fov: float) -> void:
	var to:=mark+Vector3.UP*height
	camera.fov=fov
	camera.look_at_from_position(mark+Vector3.UP*1.55+dir*distance,to)
	camera.make_current()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[1]
	trade=args[2]
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.volatile=true
	Settings.put(&"quality",2)
	Settings.put(&"resolution",1.)
	Settings.put(&"vsync",false)
	RenderingServer.render_loop_enabled=false
	seed(127)
	add_child(camera)
	var outside:=trade=="storm"
	var scene: String="topside" if outside else "l5_engine"
	level=load("res://levels/%s/%s.tscn"%[scene,scene]).instantiate()
	level.intro_cutscene=&""
	get_tree().root.add_child(level)
	level.player.invulnerable=true
	level.hud.visible=false
	lamp=level.player.view.lamp.duplicate()
	camera.add_child(lamp)
	level.player.view.lamp_on=false
	lamp.visible=not outside
	lamp.light_energy=5.5
	for i in 24:
		await get_tree().physics_frame
	if outside:
		var miner: Enemy=level.get_node("Play/RigFight/Host0")
		mark=miner.global_position
		miner.hide()
		miner.set_physics_process(false)
		heading=1.38
	else:
		mark=Vector3(12,4.02,-48.6)
		heading=PI
	dir=Vector3.FORWARD.rotated(Vector3.UP,heading)
	view(6.,1.01,37.)
	for i in 20:
		await get_tree().process_frame
		RenderingServer.force_draw(false,1./60.)
	var workers: Array[Enemy]=[model("5"),model(trade+"5")]
	for i in 2:
		workers[i].show()
		await render("six_%d"%i)
		workers[i].hide()
	# Turn around the same mark to judge the sky rim and the unloaded side.
	var old_dir:=dir
	if outside:
		dir=Vector3.FORWARD.rotated(Vector3.UP,2.08)
		camera.look_at_from_position(mark+Vector3.UP*.74+dir*6.,mark+Vector3.UP*1.075)
	else:
		lamp.visible=false
	for i in 2:
		workers[i].rotation.y=(2.08 if outside else heading)+.48
		workers[i].show()
		await render("side_%d"%i)
		workers[i].hide()
	dir=old_dir
	if args.has("detail"):
		for distance in [1.,2.5,6.,15.]:
			view(distance,1.4 if distance==1. else 1.02,56.)
			for yaw in [0,45,90,180]:
				for light in 2:
					lamp.visible=bool(light)
					for i in 2:
						var e:=workers[i]
						e.show()
						e.rotation.y=heading+deg_to_rad(yaw)
						await render("%s_%d_%d_%d"%[distance,yaw,light,i])
						e.hide()
		# Freeze the original keys, then inspect both knees, the lifted
		# sleeve and the loaded elbow as they cross the torso and floor.
		lamp.visible=true
		view(3.45,.95,46.)
		for clip in ["run","death_a","death_b"]:
			for f in 8:
				for i in 2:
					var e:=workers[i]
					e.rotation.y=heading+(-.68 if outside else .61)
					e.show()
					var player: AnimationPlayer=e.model.player
					player.play(clip,0)
					player.seek(e.model.length(clip)*f/(8. if clip=="run" else 7.01),true)
					player.pause()
					await render("%s_%d_%d"%[clip,f,i])
					e.hide()
	for worker in workers:
		worker.free()
	level.queue_free()
	await get_tree().process_frame
