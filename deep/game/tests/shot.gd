extends SceneTree
# Render any scene to a PNG. Arguments follow "--" as key=value after the two paths:
#   run.sh shot res://levels/l1_station/l1_station.tscn /tmp/a.png cam=0,2,5 look=0,1,0
# cam, look    camera position and target. Without cam the scene's own current camera is used,
#              or, for a bare model, the camera frames its bounds from yaw/pitch (degrees).
# yaw, pitch, dist   framing for models   fov=70   frames=40 (warm up; use 90+ for SDFGI)
# anim=walk time=0.4   pose an AnimationPlayer   light=1 (add studio light)   bg=202428
# views=x,y,z>x,y,z;x,y,z>x,y,z   several cam>look pairs, written as out_0.png, out_1.png ...

func _init() -> void:
	_run.call_deferred()

func _vec(text: String) -> Vector3:
	var p := text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _bounds(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for v: VisualInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		var box := v.global_transform * v.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var opt := {}
	for a in args.slice(2):
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var packed: PackedScene = load(args[0])
	if not packed:
		push_error("Cannot load " + args[0])
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	if opt.has("light"):
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(opt.get("bg", "202428"))
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("8fa3b8")
		env.ambient_light_energy = 0.5
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.ssao_enabled = true
		var world := WorldEnvironment.new()
		world.environment = env
		root.add_child(world)
		for spec: Array in [[Vector3(-45, 35, 0), "fff0dc", 2.2], [Vector3(-15, -140, 0), "7fb4ff", 1.6]]:
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = spec[0]
			sun.light_color = Color(spec[1])
			sun.light_energy = spec[2]
			sun.shadow_enabled = true
			root.add_child(sun)
	if opt.has("anim"):
		for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
			if player.has_animation(opt["anim"]):
				player.play(opt["anim"])
				player.seek(float(opt.get("time", "0")), true)
				player.pause()
	var pairs: Array = []
	if opt.has("views"):
		for item: String in opt["views"].split(";"):
			var cl := item.split(">")
			pairs.append([_vec(cl[0]), _vec(cl[1])])
	elif opt.has("cam"):
		pairs.append([_vec(opt["cam"]), _vec(opt.get("look", "0,1,0"))])
	elif not root.get_camera_3d():
		var box := _bounds(scene)
		var c := box.get_center()
		var d := float(opt.get("dist", str(box.size.length() * 1.05)))
		var yaw := deg_to_rad(float(opt.get("yaw", "150")))
		var pitch := deg_to_rad(float(opt.get("pitch", "12")))
		pairs.append([c + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * d, c])
	var cam: Camera3D
	if pairs:
		cam = Camera3D.new()
		cam.fov = float(opt.get("fov", "70"))
		cam.far = 2000
		root.add_child(cam)
	var many := pairs.size() > 1
	for i in maxi(1, pairs.size()):
		if cam:
			var dir: Vector3 = (pairs[i][1] - pairs[i][0]).normalized()
			cam.look_at_from_position(pairs[i][0], pairs[i][1], Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)
			cam.make_current()
		for f in int(opt.get("frames", "40")):
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = args[1]
		if many:
			path = path.get_basename() + "_%d.png" % i
		root.get_texture().get_image().save_png(path)
		print("SHOT ", path, "  draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"  prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "  fps ", Engine.get_frames_per_second())
	quit()
