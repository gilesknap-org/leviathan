extends SceneTree

# Release exports strip assert(), including calls made inside the expression.
func check(condition: bool) -> void:
	if not condition:
		push_error("Solo check failed")
		quit(1)

func _initialize() -> void:
	run.call_deferred()

# Take over Robot at the arch and let Human solve the left side.
func switch_at_arch(main: Node) -> void:
	var view = main.view
	view.process_mode = Node.PROCESS_MODE_INHERIT
	var robot = main.solo.robot
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	tab.alt_pressed = true
	root.push_input(tab)
	check(view.net == main.net)
	tab.alt_pressed = false
	root.push_input(tab)
	check(view.net == robot and view.echoes.role == 1)
	check(main.solo.companion == main.net)
	await process_frame
	await process_frame
	view.process_mode = Node.PROCESS_MODE_DISABLED
	check("Switch to Human" in view.stats.text and "jade" in view.hud.text)
	var p = robot.passage
	for i in 1800:
		await physics_frame
		if p.stage == 2:
			break
		var target := Vector2(1.5,-10)
		if robot.predicted.y < -9.7:
			target = p.LIFTS[1] if not p.lifted else Vector2(1.5,-26)
		if p.lifted and robot.predicted.y < -25.6:
			target = p.PLATES[1 if p.opened < 2 else 3]
		robot.control(robot.predicted.direction_to(target),Vector2.ZERO)
	check(p.stage == 2 and p.opened == 4)
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_X
	view.process_mode = Node.PROCESS_MODE_INHERIT
	root.push_input(button)
	check(view.net == main.net and view.echoes.role == 0)
	check(main.solo.companion == robot)
	await process_frame
	await process_frame
	view.process_mode = Node.PROCESS_MODE_DISABLED
	check("Switch to Robot" in view.stats.text)
	print("SOLO SWITCH COMPLETE")

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	check(main.opening != null)
	if main.opening:
		var film = main.opening
		check(not main.solo.host and not main.view)
		check(absf(film.score.stream.get_length()-196.) < .1)
		check(absf(film.crew.stream.get_length()-196.) < .1)
		var last_end := 0.
		for line in film.LINES:
			check(line[0] > last_end and line[1] > line[0] and line[1] < 196.)
			last_end = line[1]
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_SPACE
		root.push_input(key)
		check(film.paused and film.score.stream_paused and film.crew.stream_paused)
		for code in [KEY_L,KEY_RIGHT,KEY_LEFT]:
			key.keycode = code
			root.push_input(key)
			check(film.time == (168. if code == KEY_RIGHT else 158.))
			check(film.paused and film.shore.visible)
		key.keycode = KEY_SPACE
		root.push_input(key)
		check(not film.paused)
		key.keycode = KEY_F
		root.push_input(key)
		check(film.fast and film.score.stream_paused and film.crew.stream_paused)
		film._process(.5)
		check(film.time == 161.)
		root.push_input(key)
		check(not film.fast and not film.score.stream_paused and not film.crew.stream_paused)
		film.frame(17.,.016)
		check("Until we arrive" in film.caption.text)
		for quiet in [33.,36.,40.,72.,179.,183.,186.]:
			film.frame(quiet,.016)
			check(film.caption.text.is_empty())
		film.frame(169.,.016)
		check(film.title.modulate.a > .9 and film.shore.visible)
		if OS.has_environment("SOLO_SWITCH"):
			key.keycode = KEY_ESCAPE
			root.push_input(key)
		else:
			film.score.seek(195.85)
			await film.score.finished
		check(film.walk != null and not main.solo.host)
		var walk = film.walk
		if OS.has_environment("SOLO_SWITCH"):
			root.push_input(key)
		else:
			key.keycode = KEY_E
			key.physical_keycode = KEY_E
			root.push_input(key)
			check(walk.fall < 0. and walk.prompt.text.is_empty())
			var start = walk.shore.players[0]
			walk.advance(Vector2.UP,.05)
			check(walk.shore.players[0].y < start.y)
			for i in 120:
				walk.advance(Vector2.UP,.05)
			check(walk.shore.entered and walk.prompt.text.is_empty())
			walk.swap()
			check(walk.role == 1 and walk.shore.buddy.visible)
			walk.swap()
			for i in 100:
				walk.advance(Vector2.UP,.05)
			check(walk.shore.players[0].distance_to(walk.PORT) >= 1.18)
			root.push_input(key)
			check(walk.fall >= 0. and not main.solo.host)
			for i in 74:
				walk.advance(Vector2.ZERO,.05)
			check(walk.done)
		await process_frame
		await process_frame
		check(not main.opening and main.view)
	var human = main.net
	var host = main.solo.host
	check(human.deadline == 0 and main.solo.robot.deadline == 0)
	# A queued role-button press must never replace the local peer.
	var local_peer = human.peer
	check(not main.view.address.visible and main.view.address.text == "127.0.0.1")
	for choice in main.view.choices:
		check(not choice.visible)
		choice.pressed.emit()
		check(human.peer == local_peer)
	for i in 900:
		await physics_frame
		if human.present == 3 and human.passage.counts[1] == 4:
			break
	check(human.role == 0 and main.solo.robot.role == 1)
	check(human.passage.counts[0] == 0 and human.passage.counts[1] == 4)
	check("Play Wing" in main.view.hud.text)
	check("beyond those doors" in main.view.echoes.line)
	for cue in preload("res://opening/landfall.gd").CUES.values():
		check(main.view.story_voice.catalog.passage.get(cue[0]) == cue[1])
		check(ResourceLoader.exists(cue[1]))
	var readings := preload("res://opening/landfall.gd").READINGS
	for region in readings:
		for caption in readings[region]:
			check(main.view.story_voice.catalog[region][caption] == readings[region][caption])
	check(main.view.profile_path == "user://solo-player.cfg")
	check(main.view._save_look())
	check(human.positions[0] == host.SPAWN[0])
	check(host.keys[0] != host.keys[1] and host.keys[0].length() == 32)
	# Replace only the test player's keyboard with ordinary network controls.
	main.view.process_mode = Node.PROCESS_MODE_DISABLED
	var swap := OS.has_environment("SOLO_SWITCH")
	var switched := 0
	for i in 36000:
		await physics_frame
		var p = human.passage
		if human.chapter > 0 and main.view.process_mode == Node.PROCESS_MODE_DISABLED:
			check(not swap and human.keepsake == 2)
			main.view.process_mode = Node.PROCESS_MODE_INHERIT
			main.view.set_physics_process(false)
		if human.chapter > 0 and not (p.victory and human.final_region()):
			if OS.has_environment("SOLO_SWITCH") and human.chapter > switched and main.view.visible_region == human.chapter and human.passage.stage == 1:
				switched = human.chapter
				main.view.switch_requested.emit()
				check(main.view.net.role == 1 and main.view.echoes.role == 1)
				for tick in 12:
					await physics_frame
					main.view.net.control(Vector2.ZERO,Vector2.ZERO)
				main.view.switch_requested.emit()
				check(main.view.net == human and main.view.echoes.role == 0)
			main._probe_story()
			continue
		var j = p.journey if human.chapter == 0 else null
		if i % 600 == 0:
			print("FLOW ",host.positions," ",p.snapshot())
		if p.victory and human.final_region():
			check(host.chapter == 2)
			check(not OS.has_environment("SOLO_SWITCH") or switched == 2)
			main.view.process_mode = Node.PROCESS_MODE_INHERIT
			await process_frame
			await process_frame
			check("End of solo demo" in main.view.hud.text)
			check(main.view.narration.text in readings.rain)
			var path = host.save_path
			check(FileAccess.file_exists(path))
			root.close_requested.emit()
			check(not host.peer and not human.peer and not main.solo.robot.peer)
			check(not FileAccess.file_exists(path))
			# Fixed FPS advances the shutdown timer faster than the audio thread.
			await process_frame
			await process_frame
			OS.delay_msec(300)
			print("SOLO COMPLETE")
			return
		if swap and p.stage == 1:
			swap = false
			await switch_at_arch(main)
			continue
		if not j.active or j.joined():
			main._probe_story()
			continue
		# Choose Star and take Robot's default right bank. Wait at each
		# interaction until the partner responds.
		var target := Vector2(3.6,-91)
		if j.choice():
			target = Vector2(j.path(j.PERCH),-j.PERCH)
		var here: Vector2 = human.predicted
		if here.distance_to(target) > .32:
			human.control(here.direction_to(target),Vector2.ZERO)
		else:
			human.control(Vector2.ZERO,Vector2.ZERO)
			if i % 12 == 0:
				human.activate.rpc_id(1,0)
	quit(1)
