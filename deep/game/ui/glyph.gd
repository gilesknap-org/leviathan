class_name Glyph extends Control
# Draws the key cap or pad button bound to an action, for the device in use.

const XBOX := {0: ["A", "6cc04a"], 1: ["B", "d64541"], 2: ["X", "3f8ed8"], 3: ["Y", "e6b422"]}
const NINTENDO := {0: ["B", "d8d8d8"], 1: ["A", "d8d8d8"], 2: ["Y", "d8d8d8"], 3: ["X", "d8d8d8"]}
const SHOULDERS := {
	&"xbox": {4: "VIEW", 6: "MENU", 7: "LS", 8: "RS", 9: "LB", 10: "RB"},
	&"playstation": {4: "CREATE", 6: "OPTIONS", 7: "L3", 8: "R3", 9: "L1", 10: "R1"},
	&"nintendo": {4: "−", 6: "+", 7: "LS", 8: "RS", 9: "L", 10: "R"},
}
const TRIGGERS := {&"xbox": ["LT", "RT"], &"playstation": ["L2", "R2"], &"nintendo": ["ZL", "ZR"]}
const KEYS := {
	KEY_SPACE: "Space", KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_ESCAPE: "Esc",
	KEY_ENTER: "Enter", KEY_BACKSPACE: "Bksp", KEY_CAPSLOCK: "Caps", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
}

var action := &""
var fixed_code: Variant = null
var height := 34.0

func _init(action_ := &"", height_ := 34.0) -> void:
	action = action_
	height = height_
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	Settings.device_changed.connect(refresh)
	Settings.changed.connect(func(_k: StringName) -> void: refresh())
	refresh()

func refresh() -> void:
	custom_minimum_size = Vector2(_width(), height)
	queue_redraw()

func code() -> Variant:
	return fixed_code if fixed_code != null else Controls.current_code(action)

## Plain text for a binding, used in settings lists.
static func name_of(value: Variant) -> String:
	if value == null:
		return "—"
	if value is int or value is float:
		var key := int(value)
		if KEYS.has(key):
			return KEYS[key]
		var shown := DisplayServer.keyboard_get_label_from_physical(key as Key) if DisplayServer.get_name() != "headless" else key as Key
		return OS.get_keycode_string(shown if shown else key as Key)
	var text := str(value)
	match text:
		"m1": return "Mouse 1"
		"m2": return "Mouse 2"
		"m3": return "Mouse 3"
		"wu": return "Wheel ↑"
		"wd": return "Wheel ↓"
	if text.begins_with("m"):
		return "Mouse " + text.substr(1)
	var family := Controls.pad_family()
	if text.begins_with("b"):
		var n := int(text.substr(1))
		if n < 4:
			return ["Cross", "Circle", "Square", "Triangle"][n] if family == &"playstation" else (NINTENDO if family == &"nintendo" else XBOX)[n][0]
		if n >= 11 and n <= 14:
			return "D-pad " + ["↑", "↓", "←", "→"][n - 11]
		return SHOULDERS[family].get(n, "Button %d" % n)
	if text.begins_with("a"):
		var axis := int(text.substr(1, text.length() - 2))
		if axis >= 4:
			return TRIGGERS[family][axis - 4]
		return ("Left" if axis < 2 else "Right") + " stick"
	return text

func _width() -> float:
	var value: Variant = code()
	var text := str(value)
	if text.begins_with("b") and (int(text.substr(1)) < 4 or int(text.substr(1)) >= 11) or text in ["m1", "m2", "m3"]:
		return height
	return maxf(height, _face().get_string_size(name_of(value), HORIZONTAL_ALIGNMENT_LEFT, -1, int(height * 0.5)).x + height * 0.62)

func _face() -> Font:
	return Look.font(&"SemiBold")

func _draw() -> void:
	var value: Variant = code()
	var text := str(value)
	var centre := Vector2(size.x, height) * 0.5
	var r := height * 0.5 - 1.0
	if text.begins_with("b"):
		var n := int(text.substr(1))
		if n < 4:
			draw_circle(centre, r, Color("14181b"), true, -1, true)
			draw_circle(centre, r - 1, Color(1, 1, 1, 0.35), false, 1.5, true)
			if Controls.pad_family() == &"playstation":
				_symbol(n, centre, r * 0.46)
			else:
				var table: Dictionary = NINTENDO if Controls.pad_family() == &"nintendo" else XBOX
				_text(table[n][0], centre, Color(table[n][1]), height * 0.58)
			return
		if n >= 11 and n <= 14:
			_dpad(n - 11, centre, r)
			return
	if text in ["m1", "m2", "m3"]:
		_mouse(int(text[1]), centre, r)
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e9e4d8")
	style.set_corner_radius_all(int(height * (0.4 if text.begins_with("b") or text.begins_with("a") else 0.17)))
	style.border_color = Color("9a958a")
	style.border_width_bottom = 3 if value is int or value is float else 0
	draw_style_box(style, Rect2(0, 0, size.x, height))
	_text(name_of(value), centre - Vector2(0, 1), Color("14181b"), height * 0.5)

func _text(text: String, centre: Vector2, color: Color, size_: float) -> void:
	var face := _face()
	var points := int(size_)
	var box := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	draw_string(face, centre + Vector2(-box.x * 0.5, (face.get_ascent(points) - face.get_descent(points)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)

func _symbol(n: int, c: Vector2, s: float) -> void:
	match n:
		0:
			draw_line(c - Vector2(s, s), c + Vector2(s, s), Color("8fb4ff"), 2.5, true)
			draw_line(c - Vector2(s, -s), c + Vector2(s, -s), Color("8fb4ff"), 2.5, true)
		1: draw_circle(c, s, Color("ff7a70"), false, 2.5, true)
		2: draw_rect(Rect2(c - Vector2(s, s), Vector2(s, s) * 2), Color("f0a0dc"), false, 2.5)
		3:
			var p := PackedVector2Array([c + Vector2(0, -s * 1.15), c + Vector2(s * 1.1, s * 0.8), c + Vector2(-s * 1.1, s * 0.8), c + Vector2(0, -s * 1.15)])
			draw_polyline(p, Color("6fe0b8"), 2.5, true)

func _dpad(which: int, c: Vector2, r: float) -> void:
	var w := r * 0.36
	# Dark behind it, as behind the other buttons: on a pale floor the cross cannot be seen without
	for reach: Vector2 in [Vector2(r, w), Vector2(w, r)]:
		draw_rect(Rect2(c - reach, reach * 2.0).grow(1.0), Color("14181b"))
	for i in 4:
		var dir: Vector2 = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][i]
		var side := Vector2(absf(dir.y), absf(dir.x)) * w
		var a := c + dir * w * 0.9
		var b := c + dir * r
		var rect := Rect2(a - side, Vector2.ZERO).expand(a + side).expand(b + side).expand(b - side)
		draw_rect(rect, Look.BONE if i == which else Color(1, 1, 1, 0.22))

func _mouse(button: int, c: Vector2, r: float) -> void:
	var w := r * 0.68
	var body := StyleBoxFlat.new()
	body.bg_color = Color("14181b")
	body.set_corner_radius_all(int(w))
	body.border_color = Look.BONE
	body.set_border_width_all(2)
	draw_style_box(body, Rect2(c - Vector2(w, r), Vector2(w * 2, r * 2)))
	var lit := StyleBoxFlat.new()
	lit.bg_color = Look.AMBER
	match button:
		1:
			lit.corner_radius_top_left = int(w)
			draw_style_box(lit, Rect2(c - Vector2(w - 2, r - 2), Vector2(w - 3, r - 2)))
		2:
			lit.corner_radius_top_right = int(w)
			draw_style_box(lit, Rect2(c + Vector2(1, -r + 2), Vector2(w - 3, r - 2)))
		3:
			lit.set_corner_radius_all(2)
			draw_style_box(lit, Rect2(c + Vector2(-2.5, -r + 5), Vector2(5, r * 0.7)))
