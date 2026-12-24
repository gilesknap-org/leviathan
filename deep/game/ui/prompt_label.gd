class_name PromptLabel extends HBoxContainer
# Text with button glyphs: "Hold {interact} to skip". Glyphs follow the device in use.

var _source := ""
var _size := 0

func _init() -> void:
	add_theme_constant_override(&"separation", 9)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_text(text: String, size_ := 24, color := Look.BONE) -> void:
	if text == _source and size_ == _size:
		return
	_source = text
	_size = size_
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var rest := text
	while rest:
		var open := rest.find("{")
		var close := rest.find("}")
		if open < 0 or close < open:
			_word(rest, color)
			break
		_word(rest.substr(0, open), color)
		var glyph := Glyph.new(StringName(rest.substr(open + 1, close - open - 1)), size_ * 1.5)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(glyph)
		rest = rest.substr(close + 1)
	reset_size()

func _word(text: String, color: Color) -> void:
	if text.strip_edges().is_empty():
		return
	var l := Look.label(text.strip_edges(), _size, color)
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override(&"shadow_offset_y", 1)
	add_child(l)
