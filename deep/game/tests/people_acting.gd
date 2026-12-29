extends SceneTree
# A seeded staging run, using the real cut test in both checkouts. Optionally
# supply an absolute path to this script when running the baseline project.
var stage: Node
var output: FileAccess
var actors: Array[Node] = []

func _init() -> void:
	seed(180)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	seed(180)
	stage = load("res://tests/cut_stage.gd").new()
	root.add_child(stage)
	var args := OS.get_cmdline_user_args()
	output = FileAccess.open(args[0], FileAccess.WRITE)
	args.remove_at(0)
	# The dummy audio mixer advances on wall time during the slow 4K
	# render. Let the recorded 30 Hz mouth track use the fixed simulation
	# clock in both builds. Story still reads every original clip length.
	if "track" in args:
		var story := root.get_node("Story")
		story.connect(&"line_started", func(_line: StringName) -> void: story._voice.stop())
	process_frame.connect(_record)
	await stage.film(args)
	process_frame.disconnect(_record)
	output.close()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()

func _record() -> void:
	if stage._clock < 0.0 or stage._clock >= 38.0:
		return
	if actors.is_empty():
		for who in [&"olwen", &"kit", &"lamb"]:
			actors.append(current_scene.get_node("Play/" + String(who).capitalize()))
	for actor in actors:
		var face := actor.body.find_child(String(actor.who) + "_head", true, false) as MeshInstance3D
		var sk := face.get_node(face.skeleton) as Skeleton3D
		var motion: AnimationPlayer = actor.body._player
		var values := {}
		for i in face.get_blend_shape_count():
			values[face.mesh.get_blend_shape_name(i)] = face.get_blend_shape_value(i)
		var pose := PackedFloat32Array()
		for i in range(-1, sk.get_bone_count()):
			var world := sk.global_transform if i < 0 else sk.get_bone_global_pose(i)
			for axis: Vector3 in [world.origin, world.basis.x, world.basis.y, world.basis.z]:
				pose.append(axis.x)
				pose.append(axis.y)
				pose.append(axis.z)
		output.store_line(JSON.stringify([roundi(stage._clock*30), actor.who, motion.current_animation,
			motion.current_animation_position, Marshalls.raw_to_base64(pose.to_byte_array()), values]))
