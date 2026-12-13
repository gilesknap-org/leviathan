extends SceneTree

# Exercise the real menu and scene lifecycle without a display server.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var view: Node = main.view
	var net: Node = main.net
	view.profile_path = "user://ui-test-%s.cfg" % OS.get_process_id()
	view.controls.profile_path = view.profile_path
	for role in 2:
		net.story = true
		net.role = role
		net.present = 3
		net.predicted = net.positions[role]
		if role == 1:
			view.panel.hide()
			view.controls.open()
			view.controls.rebind(6)
		view.play()
		if role == 1:
			var start := InputEventJoypadButton.new()
			start.button_index = JOY_BUTTON_START
			start.pressed = true
			root.push_input(start)
			assert(view.adjusting and view.controls.visible and view.controls.waiting == -1)
			root.push_input(start)
			assert(view.adjusting and view.panel.visible and not view.address.visible)
			root.push_input(start)
			assert(view.active and not view.adjusting and not view.panel.visible)
		await process_frame
		var find
		if role == 0:
			find = InputEventMouseButton.new()
			find.button_index = MOUSE_BUTTON_MIDDLE
		else:
			find = InputEventJoypadButton.new()
			find.button_index = JOY_BUTTON_DPAD_UP
		find.pressed = true
		view._input(find)
		var other := 1-role
		for side in [-1, 1]:
			view.partner.position = view.camera.position + Vector3(side*3,0,4)
			view._locate(other)
			assert(view.locator.visible)
			assert(view.locator.text.ends_with("Turn right" if side > 0 else "Turn left"))
		view.locate_until = 0
		view._locate(other)
		assert(not view.locator.visible)
		view.partner.down = true
		view._locate(other)
		assert(view.locator.visible and view.locator.text.begins_with("Assist"))
		view.partner.visible = false
		view._locate(other)
		assert(not view.locator.visible)
		for stage in 4:
			net.passage.stage = stage
			await process_frame
			for i in 3:
				var joy := InputEventJoypadButton.new()
				joy.button_index = JOY_BUTTON_Y
				joy.pressed = true
				view._input(joy)
				await process_frame
				if not view.narration.text.begins_with("HINT"):
					quit(1)
					return
		var original: float = view.sensitivity.value
		for press in 2:
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.pressed = true
			view._input(esc)
			if press == 0:
				assert(view.adjusting and view.resume.visible and not view.address.visible)
				view.mouse_speed.value = 1.65
		assert(view.active and not view.adjusting and view.sensitivity.value == original)
		var saved := ConfigFile.new()
		assert(saved.load(view.profile_path) == OK)
		assert(is_equal_approx(saved.get_value("player","Mouse sensitivity"),1.65))
		view._open_settings()
		view.leave.pressed.emit()
		await process_frame
		if not view.panel.visible or view.active:
			quit(1)
			return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(view.profile_path))
	main.queue_free()
	await create_timer(0.3).timeout
	print("Both role menus, hints and exit paths passed")
	quit()
