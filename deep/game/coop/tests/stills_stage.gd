extends RefCounted
# The part of stills.gd that needs the game's autoloads.

func run(tree: SceneTree) -> void:
	var opt := {flags = "", out = "/tmp/two"}
	for arg in OS.get_cmdline_user_args():
		opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings.volatile = true
	var wrong := Coop.open_game(20000 + OS.get_process_id() % 9000)
	if wrong:
		push_error(wrong)
		return
	SaveFile.path = "user://stills_%d.json" % OS.get_process_id()
	Coop.paired = true
	Game.loadout.give_weapon(&"rivet_gun")
	for id: String in String(opt.flags).split(",", false):
		Game.set_flag(StringName(id))
	# step=3 for the second time at a place that comes twice
	Game.start_level(StringName(opt.level), int(opt.get("step", "-1")))
	while not is_instance_valid(Game.level) or Game.is_busy():
		await tree.process_frame
	Story.stop()
	var level := Game.level as Level
	for id: String in String(opt.flags).split(",", false):
		Game.set_flag(StringName(id))
	for zone: Node in level.find_children("*", "EncounterZone", true, false):
		zone.process_mode = Node.PROCESS_MODE_DISABLED
	var eye := Camera3D.new()
	eye.fov = 70
	level.add_child(eye)
	var n := 0
	for view: String in String(opt.views).split(";"):
		var from := level as Node3D
		if "|" in view:
			from = _named(level, view.get_slice("|", 0))
			view = view.get_slice("|", 1)
		eye.look_at_from_position(from.to_global(_at(view.get_slice(">", 0))), from.to_global(_at(view.get_slice(">", 1))))
		for i in 45:
			# The screen that says one is alone here, and the hands
			level.hud.hide()
			tree.paused = false
			level.player.view.hide()
			eye.make_current()
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s_%d.png" % [opt.out, n])
		print("saved %s_%d.png" % [opt.out, n])
		n += 1
	Coop.leave()

func _named(level: Node, id: String) -> Node3D:
	var them := level.find_children(id, "", true, false) + level.find_children("*", id, true, false)
	return them[0]

func _at(text: String) -> Vector3:
	var v := text.split_floats(",")
	return Vector3(v[0], v[1], v[2])
