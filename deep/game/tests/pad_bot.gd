class_name PadBot extends Bot
# The same player with a controller in hand: sticks, triggers and the default layout.

const BUTTONS := {jump = "b0", sprint = "b7", dash = "b9", reload = "b2", use = "b2", heal = "b11", melee = "b8", flare = "b13", grapple = "b10"}

var _stick := Vector2.ZERO

func _key(id: String, on: bool) -> void:
	if _down.get(id, false) == on:
		return
	if on:
		_down[id] = true
	else:
		_down.erase(id)
	if id.begins_with("slot"):
		# Stands for the weapon wheel.
		var pick := InputEventAction.new()
		pick.action = "weapon_" + id.substr(4)
		pick.pressed = on
		Input.parse_input_event(pick)
		return
	if BUTTONS.has(id):
		_press(BUTTONS[id], on)
		return
	_axis(JOY_AXIS_LEFT_X, float(_down.has("right")) - float(_down.has("left")))
	_axis(JOY_AXIS_LEFT_Y, float(_down.has("back")) - float(_down.has("forward")))

func _press(code: String, on: bool) -> void:
	if code.begins_with("a"):
		_axis(int(code.substr(1)) as JoyAxis, 1.0 if on else 0.0)
		return
	var event := InputEventJoypadButton.new()
	event.button_index = int(code.substr(1)) as JoyButton
	event.pressed = on
	Input.parse_input_event(event)

func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)

func _mouse(button: MouseButton, on: bool) -> void:
	_axis(JOY_AXIS_TRIGGER_RIGHT if button == MOUSE_BUTTON_LEFT else JOY_AXIS_TRIGGER_LEFT, 1.0 if on else 0.0)

## The stick that would turn this far in one tick, moved no faster than a thumb can.
func _turn(radians: Vector2) -> void:
	var step := get_physics_process_delta_time()
	var rate := PlayerView.PAD_RATE * Vector2(Settings.num(&"pad_sensitivity_x"), Settings.num(&"pad_sensitivity_y"))
	var want := (radians / step / rate).limit_length(1.0)
	var inner := Settings.num(&"dead_zone")
	if want.length() > 0.02:
		var out := inner + pow(want.length(), 1.0 / Settings.num(&"pad_curve")) * (1.0 - inner - Settings.num(&"outer_zone"))
		want = want.normalized() * out
	else:
		want = Vector2.ZERO
	_stick = _stick.move_toward(want, 9.0 * step)
	_axis(JOY_AXIS_RIGHT_X, _stick.x)
	_axis(JOY_AXIS_RIGHT_Y, _stick.y)
