class_name SheetScreen extends Screen
# A page of the notebook with a sheet on it that is moved about: by mouse, by keys or by pad.

const SPEED := 1000.0

## A MapView or a WholeView.
var _view: Control
var _held := false

func _lay(view: Control) -> void:
	_view = view
	backdrop(0.74, 3.5)
	view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	view.offset_left = 120
	view.offset_top = 104
	view.offset_right = -120
	view.offset_bottom = -104
	view.mouse_filter = MOUSE_FILTER_STOP
	view.gui_input.connect(_on_sheet)
	add_child(view)

func _on_sheet(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		_held = button.pressed
	elif button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_view.magnify(1.18 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18, button.position)
	elif event is InputEventMouseMotion and _held:
		_view.pan(-(event as InputEventMouseMotion).relative)

func _process(delta: float) -> void:
	var way := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if Controls.pad_active:
		way = (way + Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")).limit_length()
	if way:
		_view.pan(way * SPEED * delta)
	var nearer := Input.get_axis(&"map_out", &"map_in")
	if nearer:
		_view.magnify(pow(3.5, nearer * delta))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"map_find"):
		get_viewport().set_input_as_handled()
		_find()
	else:
		super(event)

## Override: back to where one is.
func _find() -> void:
	pass

func _zoom_keys() -> String:
	return "{map_out} {map_in} Zoom   " if Controls.pad_active else "{weapon_prev} Zoom   "
