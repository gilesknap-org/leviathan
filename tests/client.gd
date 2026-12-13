extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var view: Node = main.view
	var net: Node = main.net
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
		await create_timer(0.25).timeout
	main.queue_free()
	await create_timer(0.35).timeout
	print("Menu rejoin passed")
	quit()
