extends SceneTree
# A picture of one person as the game draws them: a timber wall, a floor, one warm lamp and a little cold fill.
#   photo.sh <id> <out.png> clip=idle t=1.5 views="az,dist,height,look height;..." mouth=0.4 pot=1
# plan="name,clip,t,az,dist,height,look,fov,width,height px,mouth;..." takes many pictures <out>_<name>.png in one go. probe=1 lets metal mirror the room.
# az 0 looks into the face, 90 at the person's left side. fov=45

var info: Variant


func _init() -> void:
	_run.call_deferred()


func slab(size: Vector3, at: Vector3, tint: Color, rough: float, img := "") -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	if FileAccess.file_exists(img):
		mat.albedo_texture = ImageTexture.create_from_image(Image.load_from_file(img))
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(.7, .7, .7)
	box.material = mat
	m.mesh = box
	m.position = at
	root.add_child(m)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var opt := {}
	for a in args.slice(2):
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b0d10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8e8a88")
	env.ambient_light_energy = float(opt.get("ambient", ".45"))
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var wood := String(opt.get("wood", ""))
	slab(Vector3(6, .1, 6), Vector3(0, -.05, 0), Color(.62, .5, .42), .75, wood)
	slab(Vector3(6, 3, .1), Vector3(0, 1.5, 1.1), Color(.8, .68, .56), .8, wood)
	var lamp := OmniLight3D.new()
	var at := String(opt.get("at", "-.85,2.05,-1.0")).split_floats(",")
	lamp.position = Vector3(at[0], at[1], at[2])
	lamp.light_color = Color(1, .82, .62)
	lamp.light_energy = float(opt.get("lamp", "2.2"))
	lamp.light_size = .12
	lamp.omni_range = 7
	lamp.shadow_enabled = not opt.has("noshadow")
	root.add_child(lamp)
	var fill := OmniLight3D.new()
	fill.position = Vector3(1.9, 1.7, .4)
	fill.light_color = Color(.55, .7, 1)
	fill.light_energy = .9
	fill.omni_range = 5
	root.add_child(fill)

	var person := (load(args[0]) as PackedScene).instantiate()
	root.add_child(person)
	info = JSON.parse_string(FileAccess.get_file_as_string(args[0].get_basename() + ".json"))
	if opt.has("probe"):
		var probe := ReflectionProbe.new()
		probe.size = Vector3(6, 3.2, 6)
		probe.position = Vector3(0, 1.5, -.9)
		probe.interior = true
		probe.cull_mask = 1
		root.add_child(probe)
	var cam := Camera3D.new()
	cam.fov = float(opt.get("fov", "45"))
	cam.near = .02
	root.add_child(cam)
	cam.make_current()
	root.msaa_3d = Viewport.MSAA_4X
	if opt.has("plan"):
		for shot in String(opt["plan"]).split(";", false):
			var w := shot.split(",")
			root.size = Vector2i(int(w[8]), int(w[9]))
			await pose(person, w[1], float(w[2]), float(w[10]))
			cam.fov = float(w[7])
			await take(person, cam, float(w[3]), float(w[4]), float(w[5]), float(w[6]), args[1].get_basename() + "_%s.png" % w[0], int(opt.get("frames", "6")))
		quit()
		return
	await pose(person, opt.get("clip", "idle"), float(opt.get("t", "0")), float(opt.get("mouth", "0")))
	var views := String(opt.get("views", "20,3.0,1.45,.85")).split(";")
	for i in views.size():
		var v := views[i].split_floats(",")
		await take(person, cam, v[0], v[1], v[2], v[3], args[1] if views.size() == 1 else args[1].get_basename() + "_%d.png" % i, int(opt.get("frames", "6")))
	quit()


func pose(person: Node, clip: String, t: float, mouth: float) -> void:
	for player: AnimationPlayer in person.find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(clip):
			player.play(clip)
			player.seek(t, true)
			player.pause()
	if info is Dictionary:                                            # props that this clip needs or puts away
		var now: Dictionary = info.get(clip, {})
		for m: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
			m.visible = (String(m.name) not in info.get("hidden", []) or String(m.name) in now.get("show", [])) and String(m.name) not in now.get("hide", [])
	await process_frame
	for m: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		var i := m.find_blend_shape_by_name("mouth_open")
		if i >= 0:
			m.set_blend_shape_value(i, mouth)


func take(person: Node3D, cam: Camera3D, az: float, dist: float, height: float, look: float, out: String, frames: int) -> void:
	var a := deg_to_rad(clampf(az, -60, 60))                       # beyond that the person turns, not the camera, which would leave the room
	person.rotation.y = a - deg_to_rad(az)
	cam.look_at_from_position(Vector3(-sin(a) * dist, height, -cos(a) * dist), Vector3(0, look, 0))
	for f in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("PHOTO ", out)
