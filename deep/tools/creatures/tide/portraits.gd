extends Node
# The lamp, fight room and eye line of the Station review, fixed for comparisons.
const CENTRE := Vector3(-31, 0, -29)
const ANGLE := 2.74889357189107
var direction := Vector3.FORWARD.rotated(Vector3.UP, ANGLE)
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
	e.rotation.y = ANGLE
	e.position = CENTRE
	e.model.move(0,1.0/60)
	for item in e.model.wounds.surfaces:
		var tex: Texture2D = item.get_shader_parameter(&"base_map")
		print("DRESSED ", id, " ", item.resource_name," ",item.get_shader_parameter(&"garment_dye")," ", tex.resource_path if tex else "MISSING")
	return e

func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[1]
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
	for i in range(2,args.size()):
		var e:=make_actor(args[i])
		actors.append(e)
		e.hide()
	for i in actors.size():
		var e:=actors[i]
		e.show()
		var id:=args[i+2]
		for d in [1.,2.5,6.]:
			var at:=CENTRE+Vector3.UP*1.147
			camera.look_at_from_position(at+direction*d+Vector3.UP*.24,at)
			for yaw in [0,45]:
				e.rotation.y=ANGLE+deg_to_rad(yaw)
				for f in 5:
					await get_tree().process_frame
				shot("%s_%s_%d" % [id,d,yaw])
		for angle in [0,38]:
			var face:=CENTRE+Vector3.UP*1.655+direction*.12
			camera.look_at_from_position(face+direction+Vector3.UP*.03,face)
			e.rotation.y=ANGLE+deg_to_rad(angle)
			for f in 5:
				await get_tree().process_frame
			shot("%s_face_%d"%[id,angle])
		e.hide()
	if actors.size()>1:
		for first in range(0,actors.size(),5):
			var n:=mini(5,actors.size()-first)
			var centre:=CENTRE+Vector3.UP*.99
			camera.fov=36
			camera.look_at_from_position(centre+direction*6+Vector3.UP*.46,centre)
			for i in n:
				var e:=actors[first+i]
				e.position=CENTRE+camera.global_basis.x*((i-(n-1.)*.5)*1.29)
				e.rotation.y=ANGLE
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
