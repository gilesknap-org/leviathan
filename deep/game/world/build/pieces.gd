extends SceneTree
# A picture of kit pieces side by side in warm and cold light: run.sh render --script res://world/build/pieces.gd -- out.png name name/180 ...
# A number after a slash turns the piece.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.06, 0.07)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.7, 0.8)
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.6
	stage.add_child(sun)
	var names := args.slice(1)
	var columns := ceili(sqrt(names.size() * 1.6))
	for i in names.size():
		var mesh := load("res://world/kit/%s.res" % names[i].get_slice("/", 0)) as Mesh
		if not mesh:
			push_error("No piece " + names[i])
			continue
		var box := mesh.get_aabb()
		var node := MeshInstance3D.new()
		node.mesh = mesh
		var fit := 0.8 / maxf(box.get_longest_axis_size(), 0.01)
		var turn := Basis(Vector3.RIGHT, 0.3) * Basis(Vector3.UP, 0.5 + deg_to_rad(float(names[i].get_slice("/", 1)) if "/" in names[i] else 0.0)) * Basis.from_scale(Vector3.ONE * fit)
		node.transform = Transform3D(turn, Vector3(i % columns, -float(i / columns), 0) - turn * box.get_center())
		stage.add_child(node)
		var label := Label3D.new()
		label.text = names[i]
		label.pixel_size = 0.0022
		label.position = Vector3(i % columns, -float(i / columns) - 0.47, 0.5)
		stage.add_child(label)
	var rows := ceili(names.size() / float(columns))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows, columns * 9.0 / 16.0) * 1.05
	cam.position = Vector3((columns - 1) * 0.5, -(rows - 1) * 0.5, 10)
	stage.add_child(cam)
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(args[0])
	print("PIECES %d" % names.size())
	quit()
