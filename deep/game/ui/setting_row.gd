class_name SettingRow extends Control
# One line of a settings page. Left/right (or drag, or click) changes it.

signal picked(value: Variant)

const HEIGHT := 54.0
const SPLIT := 0.5

var title := ""
var hint := ""
var key := &""
var options: Array = []
var option_values: Array = []
var low := 0.0
var high := 1.0
var step := 0.05
var format := Callable()

var _drag := false
var _tilt := 0
var _face := Look.font(&"Regular")
var _strong := Look.font(&"SemiBold")

func _init(key_: StringName, title_: String, hint_ := "") -> void:
	key = key_
	title = title_
	hint = hint_
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(0, HEIGHT)
	Screen.wire(self)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	Settings.changed.connect(func(_k: StringName) -> void: queue_redraw())

func choices(names: Array, values: Array = []) -> SettingRow:
	options = names
	option_values = values if values else range(names.size())
	return self

func toggle(off := "Off", on := "On") -> SettingRow:
	return choices([off, on], [false, true])

func slider(low_: float, high_: float, step_: float, format_ := Callable()) -> SettingRow:
	low = low_
	high = high_
	step = step_
	format = format_
	return self

func _index() -> int:
	for i in option_values.size():
		if option_values[i] == Settings.values[key]:
			return i
	return 0

func _put(value: Variant) -> void:
	if value == Settings.values[key]:
		return
	Settings.put(key, value)
	Sfx.play(&"ui_tick", null, -4.0)
	picked.emit(value)
	queue_redraw()

func _nudge(way: int) -> void:
	if options:
		_put(option_values[clampi(_index() + way, 0, options.size() - 1)])
	else:
		_put(snappedf(clampf(Settings.num(key) + way * step, low, high), step))

func _gui_input(event: InputEvent) -> void:
	# A stick reports every small movement as a press; each flick counts once.
	if event is InputEventJoypadMotion:
		var way := -1 if event.is_action_pressed(&"ui_left", true) else (1 if event.is_action_pressed(&"ui_right", true) else 0)
		if (event.is_action(&"ui_left") or event.is_action(&"ui_right")) and way != _tilt:
			_tilt = way
			if way:
				_nudge(way)
			accept_event()
		return
	if event.is_action_pressed(&"ui_left", true):
		_nudge(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		_nudge(1)
		accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		if options:
			_put(option_values[(_index() + 1) % options.size()])
		accept_event()
	var mouse := event as InputEventMouseButton
	if mouse and mouse.button_index == MOUSE_BUTTON_LEFT:
		if options and mouse.pressed:
			if mouse.position.x > size.x * SPLIT:
				_nudge(-1 if mouse.position.x < size.x * (SPLIT + 0.25) else 1)
		else:
			_drag = mouse.pressed and mouse.position.x > size.x * SPLIT
			if _drag:
				_slide(mouse.position.x)
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion and _drag:
		_slide(motion.position.x)
		accept_event()

func _track() -> Rect2:
	return Rect2(size.x * SPLIT + 10, HEIGHT * 0.5, size.x * (1.0 - SPLIT) - 130, 0)

func _slide(x: float) -> void:
	var t := _track()
	_put(snappedf(lerpf(low, high, clampf((x - t.position.x) / t.size.x, 0, 1)), step))

func _draw() -> void:
	var lit := has_focus()
	if lit:
		draw_rect(Rect2(0, 0, size.x, HEIGHT - 2), Color(Look.AMBER, 0.13))
		draw_rect(Rect2(0, 0, 3, HEIGHT - 2), Look.AMBER)
	else:
		draw_rect(Rect2(0, HEIGHT - 2, size.x, 1), Color(1, 1, 1, 0.05))
	var base := HEIGHT * 0.5 + 8
	draw_string(_face, Vector2(22, base), title, HORIZONTAL_ALIGNMENT_LEFT, size.x * SPLIT - 30, 23, Color("fff4e2") if lit else Color(Look.BONE, 0.82))
	if options:
		var left := size.x * SPLIT
		var right := size.x - 20
		var i := _index()
		var middle := (left + right) * 0.5
		var text := str(options[i])
		var wide := _strong.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(_strong, Vector2(middle - wide * 0.5, base - 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Look.BONE if lit else Color(Look.BONE, 0.75))
		_arrow(Vector2(left + 14, HEIGHT * 0.5), -1, i > 0, lit)
		_arrow(Vector2(right - 6, HEIGHT * 0.5), 1, i < options.size() - 1, lit)
		for n in options.size():
			var w := 18.0
			var x := middle + (n - (options.size() - 1) * 0.5) * (w + 4)
			draw_rect(Rect2(x - w * 0.5, HEIGHT - 11, w, 2), Look.AMBER if n == i else Color(1, 1, 1, 0.14))
	else:
		var t := _track()
		var share := inverse_lerp(low, high, Settings.num(key))
		draw_rect(Rect2(t.position + Vector2(0, -2), Vector2(t.size.x, 3)), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(t.position + Vector2(0, -2), Vector2(t.size.x * share, 3)), Look.AMBER)
		draw_rect(Rect2(t.position + Vector2(t.size.x * share - 3, -11), Vector2(6, 21)), Color("fff0d6") if lit else Look.BONE)
		var shown: String = format.call(Settings.num(key)) if format.is_valid() else "%d %%" % roundi(Settings.num(key) * 100)
		draw_string(_strong, Vector2(size.x - 100, base), shown, HORIZONTAL_ALIGNMENT_RIGHT, 80, 21, Look.BONE if lit else Color(Look.BONE, 0.75))

func _arrow(at: Vector2, way: int, able: bool, lit: bool) -> void:
	var c := Color(Look.AMBER if lit else Look.BONE, (1.0 if lit else 0.5) if able else 0.12)
	draw_polyline(PackedVector2Array([at + Vector2(-4 * way, -8), at + Vector2(4 * way, 0), at + Vector2(-4 * way, 8)]), c, 2.5, true)
