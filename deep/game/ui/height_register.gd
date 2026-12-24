class_name HeightRegister extends Screen
# Mr Lamb's height register: who is how tall, in his words, drawn to one scale beside Marlow.

const FILE := "res://core/heights.json"

var _chart := HeightChart.new()
var _name := Look.label("", 34, Look.BONE, &"Light")
var _figure := Look.label("", 25, Look.AMBER)
var _remark := Look.label("", 25, Color(Look.BONE, 0.9))

static func entries() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))

## The page belongs to Mr Lamb: creatures wait in it until he has measured somebody.
static func open_to_read() -> bool:
	var known := Game.measured_so_far()
	return entries().any(func(e: Dictionary) -> bool: return e.get("person", false) and e.id in known)

func _build() -> void:
	footer = "{ui_cancel} Back"
	backdrop(0.74, 3.5)
	var all := HBoxContainer.new()
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.offset_left = 120
	all.offset_top = 100
	all.offset_right = -160
	all.offset_bottom = -110
	all.add_theme_constant_override(&"separation", 90)
	add_child(all)
	var left := column()
	left.custom_minimum_size.x = 480
	all.add_child(left)
	left.add_child(heading("Heights", "C. Lamb, welfare"))
	left.add_child(space(30))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var list := column(0)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	var right := column(10)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	all.add_child(right)
	_chart.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_chart)
	right.add_child(space(14))
	for l: Label in [_name, _figure, _remark]:
		right.add_child(l)
	var known := Game.measured_so_far()
	for entry: Dictionary in entries():
		if entry.id == "marlow":
			_chart.marlow = entry.heights[0]
		if entry.id not in known:
			continue
		var heights: Array = entry.heights.slice(0, int(Game.measured[entry.id].times))
		var b := button(entry.name, func() -> void: pass, true, 23)
		b.focus_entered.connect(_show.bind(entry, heights))
		list.add_child(b)
		if heights:
			_chart.marks.append(heights[-1])
			var tall := Look.label("%.2f m" % heights[-1], 20, Look.DIM)
			tall.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT, PRESET_MODE_MINSIZE, 14)
			b.add_child(tall)

func _show(entry: Dictionary, heights: Array) -> void:
	_name.text = entry.name
	_figure.text = ", then ".join(heights.map(func(h: float) -> String: return "%.2f m" % h))
	if heights:
		_figure.text += "   %s" % in_feet(heights[-1])
	_figure.visible = not heights.is_empty()
	_remark.text = entry.remark
	_chart.show_beside(entry.id, heights[-1] if heights else INF)

static func in_feet(metres: float) -> String:
	var inches := roundi(metres / 0.0254)
	return "%d ft %d" % [inches / 12, inches % 12]
