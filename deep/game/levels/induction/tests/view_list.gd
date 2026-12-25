extends RefCounted
# What views.gd takes pictures of.

## Name: the node it is seen from, eye and target in that node's space.
const VIEWS := {
	arrivals = ["Arrivals", Vector3(0, 1.64, -1.0), Vector3(0, 1.5, -10)],
	arrivals_side = ["Arrivals", Vector3(2.6, 1.64, -8.2), Vector3(-3.5, 1.2, -2.5)],
	way2 = ["Way2", Vector3(0, 1.64, -0.6), Vector3(0.6, 1.1, -8)],
	way4 = ["Way4", Vector3(0, 1.64, -0.6), Vector3(0.6, 1.1, -8)],
	way5 = ["Way5", Vector3(0, 1.64, -0.6), Vector3(-0.6, 0.9, -8)],
	way8 = ["Way8", Vector3(-6.0, 1.64, -5.5), Vector3(-7.0, 0.6, -11)],
	way9 = ["Way9", Vector3(0, 1.64, -0.6), Vector3(0.6, 1.1, -8)],
	way12 = ["Way12", Vector3(0, 1.64, -0.6), Vector3(-0.6, 1.1, -8)],
	room2 = ["Room2", Vector3(-3.5, 1.64, -1.0), Vector3(-3.5, 1.4, -14)],
	line = ["Line", Vector3(0, 1.64, -1.0), Vector3(0, 0.6, -15)],
	room1 = ["Room1", Vector3(0, 1.64, -1.0), Vector3(0, 1.4, -18)],
	room3 = ["Room3", Vector3(0, 1.64, -1.0), Vector3(0, 0.8, -20)],
	room5 = ["Room5", Vector3(0, 1.64, -1.0), Vector3(-2, 3.4, -16)],
	room4 = ["Room4", Vector3(0, 1.64, -1.0), Vector3(0, 2.4, -28)],
	room6 = ["Room6", Vector3(0, 1.64, -1.0), Vector3(0, 3.0, -26)],
	room7 = ["Room7", Vector3(0, 1.64, -1.0), Vector3(0, 3.4, -18)],
	forks = ["Forks", Vector3(0, 1.64, -1.0), Vector3(0, 1.4, -10)],
	room8 = ["Room8", Vector3(4, 1.64, -4.0), Vector3(4, 0.6, -40)],
	room9 = ["Room9", Vector3(0, 1.64, -1.0), Vector3(0, 1.0, -20)],
	room10 = ["Room10", Vector3(-3, 1.64, -1.0), Vector3(-8, 1.2, -18)],
	end = ["End", Vector3(0, 1.64, -1.5), Vector3(0, 1.8, -18)],
	end_marks = ["End", Vector3(-0.8, 1.64, -12.0), Vector3(0.2, 1.4, -17)],
}

var tree: SceneTree

func run(of: SceneTree, args: PackedStringArray) -> void:
	tree = of
	var root := tree.root
	var only: PackedStringArray = []
	for a in args.slice(1):
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	var course: Induction = (load("res://levels/induction/induction.tscn") as PackedScene).instantiate()
	root.add_child(course)
	tree.current_scene = course
	for i in 20:
		await tree.process_frame
	course.hud._root.hide()
	var camera := Camera3D.new()
	camera.fov = 80.0
	camera.far = 200.0
	root.add_child(camera)
	for id: String in VIEWS:
		if only and id not in only:
			continue
		var view: Array = VIEWS[id]
		var from: Node3D = course.get_node(NodePath(view[0]))
		camera.look_at_from_position(from.to_global(view[1]), from.to_global(view[2]))
		camera.make_current()
		await _save(args[0].path_join(id + ".png"), 8)
	if not only or "hanging" in only:
		course.hud._root.show()
		course.hud._root.modulate.a = 1.0
		var line := CoopLine.new()
		course.add_child(line)
		var coach: InductionCoach = course.hud._root.get_children().filter(func(n: Node) -> bool: return n is InductionCoach)[0]
		coach.set_process(false)
		coach._now = "unclip"
		for hangs: bool in [false, true]:
			line.grips[1].hanging = hangs
			coach._show()
			coach.modulate.a = 1.0
			await _save(args[0].path_join("hint_%s.png" % ("hanging" if hangs else "standing")), 4)
		line.queue_free()
	if not only or "certificate" in only:
		var photo: InductionPhoto = course.stretch("end").photo
		course.player.global_position = photo.to_global(photo.marks[0])
		var other := CoopPartner.new()
		other.set_meta(&"coop_slot", 1)
		course.add_child(other)
		other.global_position = photo.to_global(photo.marks[1])
		await photo._snap()
		other.queue_free()
		if InductionPhoto.picture:
			InductionPhoto.picture.get_image().save_png(args[0].path_join("photo.png"))
		for i in 60:
			await tree.process_frame
		course.hud._root.show()
		course.get_node("Tally").falls = [3, 11]
		course.hud.show_summary(course)
		await _save(args[0].path_join("certificate.png"), 40)

func _save(path: String, frames: int) -> void:
	for i in frames:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
	print("saved ", path.get_file())
