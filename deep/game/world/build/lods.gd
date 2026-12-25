extends SceneTree
# Do the heavy kit pieces get lighter with distance, and can you see it happen?
#   SIZE=2560x1440 run.sh render --script res://world/build/lods.gd -- <out folder> [least triangles, 12000] [names...]
# Draws each piece alone at several distances on High, full and reduced. "off" is the share of the piece's own pixels
# that differ by more than 8 %, which is what a pop would look like. Pictures of the worst go to the folder.

const AT: Array[float] = [3.0, 6.0, 12.0, 24.0, 48.0]

var cam := Camera3D.new()
var rid: RID

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var least := float(args[1]) if args.size() > 1 else 12000.0
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/kit/kit.json"))
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(1, 0, 1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.7, 0.8)
	env.environment.ambient_light_energy = 0.4
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	stage.add_child(sun)
	cam.fov = 74.0
	root.add_child(cam)
	cam.make_current()
	rid = root.get_viewport_rid()
	var node := MeshInstance3D.new()
	stage.add_child(node)
	var names := args.slice(2) if args.size() > 2 else PackedStringArray(kit.keys().filter(func(k: String) -> bool: return kit[k].tris >= least))
	names.sort()
	for title: String in names:
		var mesh := load("res://world/kit/%s.res" % title.replace("@", "-")) as Mesh
		var box := mesh.get_aabb()
		node.mesh = mesh
		node.position = -box.get_center()
		var line := "LOD %-26s %6d tris |" % [title, kit[title].tris]
		for d in AT:
			var way := Vector3(0.55, 0.3, 0.8).normalized()
			cam.look_at_from_position(way * (d + box.size.length() * 0.3), Vector3.ZERO)
			var full := await _shot(0.0)
			var less := await _shot(1.2)
			var off := _off(full[0], less[0])
			line += "  %2.0f m %3.0f%% off %4.1f%%" % [d, 100.0 * less[1] / maxf(full[1], 1.0), off]
			if off > 4.0:
				var both := Image.create(2560, 720, false, Image.FORMAT_RGB8)
				for k in 2:
					var half: Image = [full, less][k][0]
					both.blit_rect(half, Rect2i(640, 360, 1280, 720), Vector2i(1280 * k, 0))
				both.save_jpg("%s/%s_%02d.jpg" % [args[0], title.replace("@", "-"), d], 0.88)
		print(line)
	quit()

func _shot(threshold: float) -> Array:
	root.mesh_lod_threshold = threshold
	for i in 3:
		await process_frame
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return [picture, RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]

func _off(a: Image, b: Image) -> float:
	var x := a.get_data()
	var y := b.get_data()
	var own := 0
	var bad := 0
	for i in range(0, x.size(), 3 * 7):
		if x[i] > 200 and x[i + 1] < 40 and x[i + 2] > 200:
			continue
		own += 1
		if absi(x[i] - y[i]) + absi(x[i + 1] - y[i + 1]) + absi(x[i + 2] - y[i + 2]) > 60:
			bad += 1
	return 100.0 * bad / maxi(own, 1)
