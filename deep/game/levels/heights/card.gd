class_name HeightsCard extends CanvasLayer
# What a game shows while it is being played: a score, a line of controls, and a power meter.

var _score := Look.label("", 40, Color("ffe9a8"), &"Bold")
var _hint := PromptLabel.new()
var _meter := Control.new()
var _power := 0.0
var _mark := -1.0

func _init() -> void:
	layer = 6
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_score.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_score.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_score.offset_top = 60
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.add_theme_color_override(&"font_outline_color", Color("22162e"))
	_score.add_theme_constant_override(&"outline_size", 10)
	root.add_child(_score)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -70
	root.add_child(_hint)
	_meter.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_meter.offset_left = -170
	_meter.offset_right = 170
	_meter.offset_top = -170
	_meter.offset_bottom = -140
	_meter.visible = false
	_meter.draw.connect(_draw_meter)
	root.add_child(_meter)

func score(text: String) -> void:
	_score.text = text

func hint(text: String) -> void:
	_hint.set_text(text, 24)

## 0 to 1, or below 0 to hide. mark: the sweet spot.
func meter(power: float, mark := -1.0) -> void:
	_meter.visible = power >= 0.0
	_power = power
	_mark = mark
	_meter.queue_redraw()

func _draw_meter() -> void:
	var s := _meter.size
	_meter.draw_rect(Rect2(Vector2(-5, -5), s + Vector2(10, 10)), Color("22162e"))
	for i in 20:
		var u := (i + 0.5) / 20.0
		var on := u <= _power
		var c := Color("41d97a").lerp(Color("ffd23f"), clampf(u * 2.0, 0, 1)).lerp(Color("ff4a3a"), clampf(u * 2.0 - 1.0, 0, 1))
		_meter.draw_rect(Rect2(s.x * i / 20.0 + 1.5, 0, s.x / 20.0 - 3.0, s.y), c if on else c.darkened(0.75))
	if _mark >= 0.0:
		_meter.draw_rect(Rect2(s.x * _mark - 2, -9, 4, s.y + 18), Color.WHITE)
