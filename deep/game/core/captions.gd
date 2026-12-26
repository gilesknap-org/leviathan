class_name Captions extends CanvasLayer
# Subtitles: speaker in small amber capitals, the words below, long speech split into pages.

const PAGE := 92
## Sounds that matter to somebody who cannot hear them: the words, and the least time between
## two showings in seconds.
const CUES := {
	thump_far = ["[distant thump]", 60.0], thump_mid = ["[distant thump]", 60.0], thump_near = ["[loud thump]", 60.0],
	foreman_saw_tell = ["[saw starts]", 6.0], barrel_fuse = ["[barrel hisses]", 1.0],
}
var _box := VBoxContainer.new()
var _who := Label.new()
var _text := Label.new()
var _back := PanelContainer.new()
var _tween: Tween
var _cue := Label.new()
var _cue_tween: Tween
var _cued := {}

func _init() -> void:
	layer = 60
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.01, 0.012, 0.015, 0.62)
	style.set_corner_radius_all(3)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 9
	style.content_margin_bottom = 11
	_back.add_theme_stylebox_override(&"panel", style)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_back.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_back.modulate.a = 0.0
	add_child(_back)
	_box.add_theme_constant_override(&"separation", 1)
	_back.add_child(_box)
	for label: Label in [_who, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(label)

func _ready() -> void:
	_who.add_theme_font_override(&"font", Look.font(&"SemiBold", 3))
	_who.add_theme_color_override(&"font_color", Look.AMBER)
	_text.add_theme_font_override(&"font", Look.font(&"Regular"))
	_text.add_theme_color_override(&"font_color", Color("f2efe8"))
	_cue.add_theme_font_override(&"font", Look.font(&"Regular"))
	_cue.add_theme_color_override(&"font_color", Color("cfcabd"))
	_cue.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	_cue.add_theme_constant_override(&"outline_size", 6)
	_cue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cue.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cue.offset_bottom = -66.0
	_cue.offset_top = -66.0
	_cue.modulate.a = 0.0
	add_child(_cue)
	Sfx.played.connect(cue)

## Called for every sound played; only the ones in the table are shown.
func cue(sound: StringName, at: Variant) -> void:
	if not CUES.has(String(sound)) or not Settings.on(&"subtitles"):
		return
	var words: Array = CUES[String(sound)]
	var now := Time.get_ticks_msec() * 0.001
	if now - _cued.get(words[0], -1000.0) < words[1]:
		return
	var camera := get_viewport().get_camera_3d()
	if at != null and camera and camera.global_position.distance_to(at) > Sfx.reach(sound):
		return
	_cued[words[0]] = now
	_cue.text = words[0]
	_cue.add_theme_font_size_override(&"font_size", int(24 * Settings.num(&"subtitle_size")))
	if _cue_tween:
		_cue_tween.kill()
	_cue_tween = create_tween()
	_cue_tween.tween_property(_cue, "modulate:a", 1.0, 0.1)
	_cue_tween.tween_interval(1.6)
	_cue_tween.tween_property(_cue, "modulate:a", 0.0, 0.4)

## `only_here`: somebody asked for it and nothing speaks it, so it is shown without subtitles as well.
func show_line(who: String, text: String, seconds: float, id := "", only_here := false) -> void:
	if not (only_here or Settings.on(&"subtitles")) or text.is_empty():
		return
	var size := Settings.num(&"subtitle_size")
	_who.text = who
	_who.visible = who != ""
	_who.add_theme_font_size_override(&"font_size", int(19 * size))
	_who.add_theme_color_override(&"font_color", Color("9fb8c4") if id in ["call", "halden"] else Look.AMBER)
	_text.add_theme_font_size_override(&"font_size", int(31 * size))
	_back.offset_bottom = -118.0
	_back.offset_top = -118.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var pages := paginate(text, int(PAGE / maxf(size, 0.8)))
	var total := maxf(text.length(), 1)
	for i in pages.size():
		_tween.tween_callback(_set_page.bind(pages[i]))
		if i == 0:
			_tween.tween_property(_back, "modulate:a", 1.0, 0.12)
		_tween.tween_interval(maxf(seconds * pages[i].length() / total - (0.12 if i == 0 else 0.0), 0.2))

func clear() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_back, "modulate:a", 0.0, 0.25)

func _set_page(text: String) -> void:
	_text.text = text

## Nothing hangs over a menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()
	elif what == NOTIFICATION_UNPAUSED:
		show()

## Break speech into readable pages at sentence ends where possible, two lines at most.
static func paginate(text: String, limit: int) -> PackedStringArray:
	var pages := PackedStringArray()
	var page := ""
	for word in text.split(" ", false):
		var ended := page.length() > limit * 0.45 and page[-1] in ".?!…"
		if page and (page.length() + word.length() + 1 > limit or ended):
			pages.append(_wrap(page))
			page = ""
		page += (" " if page else "") + word
	if page:
		pages.append(_wrap(page))
	return pages

static func _wrap(page: String) -> String:
	if page.length() <= 48:
		return page
	var middle := page.length() / 2
	var best := -1
	for i in page.length():
		if page[i] == " " and (best < 0 or absi(i - middle) < absi(best - middle)):
			best = i
	return page if best < 0 else page.substr(0, best) + "\n" + page.substr(best + 1)
