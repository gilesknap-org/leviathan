extends SceneTree

# Test remapping with synthetic input, including swapping two occupied bindings.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var panel := preload("res://controls.gd").new()
	root.add_child(panel)
	panel.build(ConfigFile.new(),StyleBoxFlat.new(),"user://test-controls.cfg")
	panel.open()
	var keyboard := InputEventKey.new()
	keyboard.physical_keycode = KEY_H
	keyboard.pressed = true
	panel.rebind(4)
	panel._input(keyboard)
	assert(panel.pressed(keyboard,4) and not panel.pressed(keyboard,5))
	assert(panel.binding(4) == "H" and panel.binding(5) == "E")
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_Y
	panel.rebind(6)
	root.focus_exited.emit()
	root.push_input(button)
	if panel.waiting != 6 or panel.binding(6) != "A" or not root.is_input_handled():
		push_error("Background controller input reached the settings menu")
		quit(1)
		return
	root.focus_entered.emit()
	root.push_input(button)
	assert(panel.binding(6) == "Y" and panel.binding(7) == "A")
	assert(panel.pressed(button,4))
	for index in panel.keys.size():
		for cancel in [JOY_BUTTON_B, JOY_BUTTON_START]:
			var original := panel.keys.duplicate()
			panel.rebind(index)
			button.button_index = cancel
			panel._input(button)
			assert(panel.waiting == -1 and panel.keys == original and panel.visible)
	panel.rebind(7)
	button.button_index = JOY_BUTTON_LEFT_SHOULDER
	panel._input(button)
	assert(panel.binding(7) == "LB" and panel.pressed(button,5))
	print("Keyboard and pad binding checks passed")
	quit()
