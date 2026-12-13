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
	for role in 2:
		net.story = true
		net.role = role
		net.present = 3
		net.predicted = net.positions[role]
		view.play()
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
		for press in 2:
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.pressed = true
			view._input(esc)
		await process_frame
		if not view.panel.visible or view.active:
			quit(1)
			return
	main.queue_free()
	await create_timer(0.3).timeout
	print("Both role menus, hints and exit paths passed")
	quit()
