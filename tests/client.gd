extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var view: Node = main.view
	var net: Node = main.net
	if main.args.has("--pair"):
		await pair(main)
		return
	for i in 3:
		var role := i%2
		view.choices[role].pressed.emit()
		var until := Time.get_ticks_msec()+4000
		while not view.active and Time.get_ticks_msec()<until:
			await process_frame
		if net.role != role:
			push_error("Join failed: "+view.message.text)
			quit(1)
			return
		await create_timer(0.25).timeout
		for press in 2:
			var event := InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_START
			event.pressed = true
			view._input(event)
			if not view.active or view.adjusting != (press == 0):
				quit(1)
				return
		view._open_settings()
		view.leave.pressed.emit()
		await create_timer(0.25).timeout
	main.queue_free()
	await create_timer(0.35).timeout
	print("Menu rejoin passed")
	quit()

func pair(main: Node) -> void:
	var view: Node = main.view
	var net: Node = main.net
	var role := int(main.args.has("--second"))
	var key := KEY_J if role else KEY_K
	var mouse := 1.25 + role
	var controller := 0.75 + role
	if main.args.has("--restart"):
		if not is_equal_approx(view.mouse_speed.value, mouse) or not is_equal_approx(view.sensitivity.value, controller):
			push_error("Separate look settings did not survive restart")
			quit(1)
			return
		if view.controls.keys[4] != key or view.invert.button_pressed != bool(role):
			push_error("Profile settings did not survive restart")
			quit(1)
			return
	else:
		view.invert.button_pressed = bool(role)
		view.controls.keys[4] = key
		view.controls.save()
	view.choices[role].pressed.emit()
	var until := Time.get_ticks_msec()+6000
	while net.present != 3 and Time.get_ticks_msec() < until:
		await process_frame
	if net.role != role or net.present != 3:
		push_error("Pair failed to join: "+view.message.text)
		quit(1)
		return
	if main.args.has("--first-run"):
		view._open_settings()
		view.mouse_speed.value = mouse
		view.sensitivity.value = controller
		await create_timer(2.0).timeout
		if not view.adjusting or net.present != 3 or net.role != role:
			push_error("Pair lost presence while adjusting settings")
			quit(1)
			return
		view.resume.pressed.emit()
	var focused := role == int(main.args.has("--restart"))
	if not focused:
		root.focus_exited.emit()
	var find := InputEventJoypadButton.new()
	find.pressed = true
	find.button_index = JOY_BUTTON_DPAD_UP
	view._input(find)
	if (view.locate_until > 0) != focused:
		push_error("Pad input reached the wrong window")
		quit(1)
		return
	var move := InputEventKey.new()
	move.physical_keycode = KEY_W
	move.pressed = true
	Input.parse_input_event(move)
	var start: Vector2 = net.predicted
	await create_timer(2.0).timeout
	if (net.predicted != start) != focused:
		push_error("Movement reached the wrong window")
		quit(1)
		return
	if net.role != role or net.present != 3:
		push_error("Pair failed to stay connected")
		quit(1)
		return
	print("Pair connected, role ", role)
	# Let the other client finish checking presence before disconnecting.
	await create_timer(0.4).timeout
	net.fail("Test complete")
	main.queue_free()
	await create_timer(0.35).timeout
	quit()
