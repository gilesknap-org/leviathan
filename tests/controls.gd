extends SceneTree

# Test remapping with synthetic input, including swapping two occupied bindings.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var panel := preload("res://controls.gd").new()
	root.add_child(panel)
	panel.build(ConfigFile.new(),StyleBoxFlat.new())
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
	panel._input(button)
	assert(panel.binding(6) == "Y" and panel.binding(7) == "A")
	assert(panel.pressed(button,4))
	panel.rebind(7)
	button.button_index = JOY_BUTTON_START
	panel._input(button)
	assert(panel.binding(7) == "A")
	button.button_index = JOY_BUTTON_LEFT_SHOULDER
	panel._input(button)
	assert(panel.binding(7) == "LB" and panel.pressed(button,5))
	print("Keyboard and pad binding checks passed")
	quit()
