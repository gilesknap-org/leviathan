extends Node
# Compare every worker on the same mark with a clean background plate and
# a flat silhouette. Hide intervening scenery by advancing the near plane.
var camera:=Camera3D.new()
var lamp: SpotLight3D
var actors:Array[Node3D]=[]
var output:String
var level:Level
var tag_material:=ShaderMaterial.new()
var size:=Vector2i(1920,1080)
var angles:=[0,180]
var distances:=[2,4,8,15]
var rooms:=[
	["canteen",Vector3(1.9,0,-32.2),PI],
	["tunnel",Vector3(2.,-5.3,-48.),PI],
	["dorm",Vector3(-31,0,-29),2.74889357],
	["timber",Vector3(-46.4,.05,48.4),-PI/2.],
	["yard",Vector3(0,0,27),PI]]
var matte:=false
var ids:=[0,1,2,3,4,5,6,7,8,9,10]

func add_workers() -> void:
	for id in ids:
		var actor:Node3D
		var ap:AnimationPlayer
		if id==0:
			actor=load("res://tide_donors/host.glb").instantiate()
			add_child(actor)
			ap=actor.find_children("*","AnimationPlayer",true,false)[0]
		else:
			var e:=Host.new()
			e.model.look=EnemyModel.Looks.named(&"host",str(id))
			assert(e.model.look>0)
			add_child(e)
			e.set_physics_process(false)
			e.agent.avoidance_enabled=false
			ap=e.model.player
			actor=e
		actor.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		ap.play("walk",0)
		ap.seek(ap.current_animation_length*.31,true)
		ap.advance(0.)
		ap.pause()
		actor.process_mode=Node.PROCESS_MODE_DISABLED
		actor.hide()
		actors.append(actor)

func turn_mask(actor:Node3D,on:bool) -> void:
	for m: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		m.material_override=tag_material if on else null

func snap(label:String,depth:int,frames:int) -> void:
	for i in frames:
		RenderingServer.force_draw(false,1./60.)
	var im:=get_tree().root.get_texture().get_image()
	var h:int=min(1080,ceil(2230./depth))
	var w:int=int(h*.68)
	im=im.get_region(Rect2i((size.x-w)/2,(size.y-h)/2,w,h))
	if h>560:
		im.resize(380,560,Image.INTERPOLATE_BILINEAR)
	assert(im.save_jpg(output.path_join(label+".jpg"),.99)==OK)

func measure(place:String,mark:Vector3,angle:float) -> void:
	var dir:=Vector3.FORWARD.rotated(Vector3.UP,angle)
	level.player.place(Transform3D(Basis.IDENTITY,mark+dir*3.+Vector3.UP*.08))
	camera.make_current()
	for e in actors:
		e.global_position=mark
	for f in 38:
		await get_tree().physics_frame
	level.process_mode=Node.PROCESS_MODE_DISABLED
	for a in angles:
		for e in actors:
			e.rotation.y=angle+deg_to_rad(a)
			e.force_update_transform()
		for d in distances:
			camera.near=max(.04,d-1.1)
			camera.look_at_from_position(mark+dir*d+Vector3.UP*1.53,mark+Vector3.UP*.96)
			camera.force_update_transform()
			camera.make_current()
			await get_tree().process_frame
			var p:="%s_%d_%d"%[place,a,d]
			if place=="canteen" and matte:
				lamp.visible=false
				for k in actors.size():
					var e:=actors[k]
					turn_mask(e,true)
					e.show()
					snap("tag_%d_%d_%d"%[a,d,ids[k]],d,4)
					e.hide()
					turn_mask(e,false)
			for light in 2:
				lamp.visible=bool(light)
				snap(p+"_%d_bg"%light,d,9)
				for k in actors.size():
					actors[k].show()
					snap(p+"_%d_%d"%[light,ids[k]],d,5)
					actors[k].hide()
			print("METER ",p," ",Time.get_ticks_msec())
	level.process_mode=Node.PROCESS_MODE_INHERIT

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	output=args[1]
	matte=args.has("matte")
	if args.has("fast"):
		ids=[0,1,2,4,6,8,9,10]
		distances=[2,8]
	if args.has("front"):
		angles=[0]
	DirAccess.make_dir_recursive_absolute(output)
	Settings.volatile=true
	Settings.put(&"quality",2)
	Settings.put(&"resolution",1.)
	Settings.put(&"subtitles",false)
	Settings.put(&"vsync",false)
	RenderingServer.render_loop_enabled=false
	seed(127)
	var tag:=Shader.new()
	tag.code="shader_type spatial; render_mode unshaded, fog_disabled, cull_disabled; void fragment(){ALBEDO=vec3(0.,1.,0.);}"
	tag_material.shader=tag
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.fov=61
	assert(get_tree().root.size==size)
	for id in ["l1_station","l2_workings"]:
		if args.has("station") and id=="l2_workings" or args.has("works") and id=="l1_station":
			continue
		level=load("res://levels/%s/%s.tscn"%[id,id]).instantiate()
		level.intro_cutscene=&""
		Game.level_id=StringName(id)
		Game.loadout=Loadout.from_dict(level.test_loadout)
		get_tree().root.add_child(level)
		get_tree().current_scene=level
		await level.began
		Quality.set_tier(Quality.HIGH,get_tree())
		level.player.invulnerable=true
		level.hud.hide()
		level.player.view.lamp_on=false
		level.player.view.hands.hide()
		for zone: Node in level.find_children("*","EncounterZone",true,false):
			zone.trigger=EncounterZone.Trigger.MANUAL
		for actor: Node in level.find_children("*","Enemy",true,false):
			actor.hide()
			actor.set_physics_process(false)
		lamp=level.player.view.lamp.duplicate()
		camera.add_child(lamp)
		add_workers()
		for q in rooms:
			if (q[0] in ["yard","timber"])!=(id=="l2_workings"):
				continue
			if args.has("one") and q[0]!="canteen":
				continue
			await measure(q[0],q[1],q[2])
		for e in actors:
			e.free()
		actors.clear()
		lamp.free()
		get_tree().current_scene=null
		level.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
