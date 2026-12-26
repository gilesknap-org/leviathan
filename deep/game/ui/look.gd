class_name Look
# The interface's visual language: near-black glass, bone text, Halden amber, thin rules.

const AMBER := Color("e39a3b")
const BONE := Color("e9e4d8")
const DIM := Color("8d9294")
const FAINT := Color("4b5257")
const INK := Color("07090b")
const PANEL := Color(0.03, 0.038, 0.045, 0.88)
const RED := Color("c8402f")
const SAFE_BLUE := Color("5ab4ff")

static var _fonts := {}
static var _theme: Theme

## weight: Light, Regular, SemiBold or Heavy. `tracking` spreads letters, for capitals.
static func font(weight: StringName, tracking := 0) -> Font:
	var key := "%s/%d" % [weight, tracking]
	if not _fonts.has(key):
		var path := "res://ui/fonts/Aileron-%s.otf" % weight
		var base: Font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
		var face := FontVariation.new()
		face.base_font = base
		face.spacing_glyph = tracking
		_fonts[key] = face
	return _fonts[key]

## Points for what is read during play, at the size the player chose.
static func play_size(points: int) -> int:
	return roundi(points * Settings.num(&"hud_size"))

## A dark edge for words that lie straight on the picture: bone on a bright sky or a pale wall cannot be read without.
static func halo(l: Label) -> Label:
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override(&"shadow_offset_x", 0)
	l.add_theme_constant_override(&"shadow_offset_y", 1)
	l.add_theme_constant_override(&"shadow_outline_size", 10)
	return l

static func label(text: String, size: int, color := BONE, weight := &"Regular", tracking := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font(weight, tracking))
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rule(color := FAINT, thickness := 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, thickness)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## The name of a page, lit while that page is open.
static func tab(text: String, open: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.add_theme_font_size_override(&"font_size", 22)
	b.add_theme_font_override(&"font", font(&"SemiBold"))
	var under := box(Color.TRANSPARENT, Vector4(18, 8, 18, 12), AMBER, Vector4(0, 0, 0, 3))
	b.add_theme_stylebox_override(&"pressed", under)
	b.add_theme_stylebox_override(&"hover_pressed", under)
	b.add_theme_stylebox_override(&"normal", box(Color.TRANSPARENT, Vector4(18, 8, 18, 12)))
	b.pressed.connect(open)
	return b

static func box(color: Color, margins := Vector4(0, 0, 0, 0), border := Color.TRANSPARENT, sides := Vector4.ZERO) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.content_margin_left = margins.x
	s.content_margin_top = margins.y
	s.content_margin_right = margins.z
	s.content_margin_bottom = margins.w
	s.border_color = border
	s.border_width_left = int(sides.x)
	s.border_width_top = int(sides.y)
	s.border_width_right = int(sides.z)
	s.border_width_bottom = int(sides.w)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(&"Regular")
	t.default_font_size = 24
	var pad := Vector4(22, 10, 22, 11)
	for type: String in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", type, box(Color(1, 1, 1, 0.0), pad))
		t.set_stylebox("hover", type, box(Color(1, 1, 1, 0.05), pad, AMBER, Vector4(3, 0, 0, 0)))
		t.set_stylebox("focus", type, box(Color(AMBER, 0.13), pad, AMBER, Vector4(3, 0, 0, 0)))
		t.set_stylebox("pressed", type, box(Color(AMBER, 0.24), pad, AMBER, Vector4(3, 0, 0, 0)))
		t.set_stylebox("hover_pressed", type, box(Color(AMBER, 0.24), pad, AMBER, Vector4(3, 0, 0, 0)))
		t.set_stylebox("disabled", type, box(Color(1, 1, 1, 0.0), pad))
		t.set_color("font_color", type, Color(BONE, 0.82))
		t.set_color("font_hover_color", type, BONE)
		t.set_color("font_focus_color", type, Color("fff4e2"))
		t.set_color("font_pressed_color", type, Color("fff4e2"))
		t.set_color("font_disabled_color", type, FAINT)
	t.set_color("font_color", "Label", BONE)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Vector4(40, 34, 40, 34), Color(1, 1, 1, 0.07), Vector4(1, 1, 1, 1)))
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.14), Vector4(0, 2, 0, 2)))
	t.set_stylebox("grabber_area", "HSlider", box(Color(AMBER, 0.85), Vector4(0, 2, 0, 2)))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(AMBER, Vector4(0, 2, 0, 2)))
	t.set_icon("grabber", "HSlider", _knob(BONE))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color("fff0d6")))
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(Color(1, 1, 1, 0.04), Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber", bar, box(Color(1, 1, 1, 0.22), Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber_highlight", bar, box(Color(AMBER, 0.7), Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber_pressed", bar, box(AMBER, Vector4(3, 3, 3, 3)))
	t.set_stylebox("focus", "HSlider", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t

static func _knob(color: Color) -> ImageTexture:
	var image := Image.create(6, 22, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
