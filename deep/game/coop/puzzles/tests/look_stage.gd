extends RefCounted
# The part of look.gd that needs the game's autoloads.

func run(tree: SceneTree) -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var out: String = args.get("out", "/tmp/look")
	DirAccess.make_dir_recursive_absolute(out)
	var rooms := {}
	for shot: String in args.at.split(","):
		var bits := shot.split(":")
		rooms.get_or_add(int(bits[0]), []).append([float(bits[1]), bits[2]])
	for number: int in rooms:
		var shots: Array = rooms[number]
		shots.sort_custom(func(l: Array, r: Array) -> bool: return l[0] < r[0])
		var play := RoomPlays.new()
		await play.start(tree, number)
		var free_ := Camera3D.new()
		free_.fov = 65
		play.level.add_child(free_)
		for pilot: Pilot in play.level.pilots:
			_dress(pilot.player)
		play.solve(number)
		var ticks := 0
		for shot: Array in shots:
			# Nothing need be drawn on the way there.
			RenderingServer.render_loop_enabled = false
			while ticks < shot[0] * 60.0 - 6:
				await tree.physics_frame
				ticks += 1
			if shot[1] in ["high", "low"]:
				# Through A's eyes, striking that fork.
				ForkTool.of(play.a.player)._ready_hands()
				ForkTool.of(play.a.player).note = shot[1]
				ForkTool.of(play.a.player).show_strike()
			_eyes(play, free_, "a" if shot[1] in ["high", "low"] else shot[1])
			RenderingServer.render_loop_enabled = true
			for i in 6:
				await tree.process_frame
				ticks += 1
			await RenderingServer.frame_post_draw
			var path := "%s/room%d_%s_%s.png" % [out, number, shot[0], shot[1]]
			tree.root.get_texture().get_image().save_png(path)
			print("saved ", path, "  A ", play.at(play.a).snappedf(0.1), " B ", play.at(play.b).snappedf(0.1), " said ", play.log_)
		play.stop()
		RenderingServer.render_loop_enabled = true
		await play.end()

## A plain figure for each, seen by everyone but its owner.
func _dress(player: Player) -> void:
	var slot := Pair.slot_of(player)
	var suit := Build.paint(["9c4a26", "c0962a"][slot], 0.0, 0.8)
	var doll := Node3D.new()
	doll.name = "Doll"
	player.add_child(doll)
	Build.part(doll, Build.ball(Vector3(0.5, 1.3, 0.4), 16), suit, Vector3(0, 0.75, 0))
	Build.part(doll, Build.ball(Vector3.ONE * 0.36, 16), Build.paint("b0803c", 0.8, 0.35), Vector3(0, 1.55, 0))
	var line := LineHud.new()
	player.add_child(line)
	line.setup(LineTool.of(player))
	var fork := ForkHud.new()
	player.add_child(fork)
	fork.setup(ForkTool.of(player))

func _eyes(play: RoomPlays, free_: Camera3D, who: String) -> void:
	for pilot: Pilot in play.level.pilots:
		var mine := who == ("a" if pilot == play.a else "b")
		pilot.player.controlled = mine
		pilot.player.get_node(^"Doll").visible = not mine
		if mine:
			pilot.player.view.camera.make_current()
	if who == "x":
		var middle := (play.a.player.global_position + play.b.player.global_position) * 0.5 + Vector3.UP
		var wide := clampf(play.a.player.global_position.distance_to(play.b.player.global_position), 4.0, 12.0)
		free_.look_at_from_position(middle + Vector3(0.35, 0.3, 0.1).normalized() * wide * 0.9, middle)
		free_.make_current()
