class_name SettingsScreen extends Screen

const PAGES: Array[String] = ["Picture", "Sound", "Mouse and stick", "Buttons", "Comfort"]

var _tabs := HBoxContainer.new()
var _rows := column(0)
var _scroll := ScrollContainer.new()
var _hint := Look.label("", 20, Look.DIM)
var _page := 0
var _listening := false

func _build() -> void:
	footer = "{ui_accept} Change   {ui_cancel} Back   {tab_left} {tab_right} Page"
	backdrop(0.72, 3.5)
	var all := column(0)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.offset_left = 120
	all.offset_top = 90
	all.offset_right = -120
	all.offset_bottom = -110
	add_child(all)
	all.add_child(heading("Settings"))
	all.add_child(space(26))
	_tabs.add_theme_constant_override(&"separation", 6)
	all.add_child(_tabs)
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i]
		b.focus_mode = FOCUS_NONE
		b.toggle_mode = true
		b.add_theme_font_size_override(&"font_size", 22)
		b.add_theme_font_override(&"font", Look.font(&"SemiBold"))
		var under := Look.box(Color.TRANSPARENT, Vector4(18, 8, 18, 12), Look.AMBER, Vector4(0, 0, 0, 3))
		b.add_theme_stylebox_override(&"pressed", under)
		b.add_theme_stylebox_override(&"hover_pressed", under)
		b.add_theme_stylebox_override(&"normal", Look.box(Color.TRANSPARENT, Vector4(18, 8, 18, 12)))
		b.pressed.connect(_show_page.bind(i))
		_tabs.add_child(b)
	all.add_child(Look.rule(Color(1, 1, 1, 0.12)))
	all.add_child(space(14))
	var split := HBoxContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_theme_constant_override(&"separation", 70)
	all.add_child(split)
	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio = 2.2
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	split.add_child(_scroll)
	_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_hint.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_child(_hint)
	_show_page(0)

func _unhandled_input(event: InputEvent) -> void:
	if _listening:
		return
	if event.is_action_pressed(&"tab_right"):
		_show_page((_page + 1) % PAGES.size())
	elif event.is_action_pressed(&"tab_left"):
		_show_page((_page + PAGES.size() - 1) % PAGES.size())
	else:
		super(event)
		return
	Sfx.play(&"ui_move")
	get_viewport().set_input_as_handled()

func _show_page(index: int) -> void:
	_page = index
	for i in _tabs.get_child_count():
		(_tabs.get_child(i) as Button).set_pressed_no_signal(i == index)
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	match index:
		0: _picture()
		1: _sound()
		2: _aim()
		3: _buttons()
		4: _comfort()
	_link_ends()
	if is_inside_tree():
		_last_focus = null
		_focus_first.call_deferred()

## The page's own list wraps from bottom to top.
func _link_ends() -> void:
	var rows := _rows.get_children().filter(func(c: Node) -> bool: return c is Control and (c as Control).focus_mode == FOCUS_ALL)
	if rows.size() > 1:
		var first: Control = rows[0]
		var last: Control = rows[-1]
		first.focus_neighbor_top = first.get_path_to(last)
		last.focus_neighbor_bottom = last.get_path_to(first)

func _row(key: StringName, title: String, hint := "") -> SettingRow:
	var r := SettingRow.new(key, title, hint)
	r.focus_entered.connect(func() -> void: _hint.text = hint)
	_rows.add_child(r)
	return r

func _section(text: String) -> void:
	_rows.add_child(space(16))
	_rows.add_child(Look.label("   " + text.to_upper(), 14, Look.AMBER, &"SemiBold", 3))
	_rows.add_child(space(4))

func _picture() -> void:
	_row(&"quality", "Quality", "Sets everything under Detail in one go. High is meant for a strong gaming PC. If the game stutters, try Medium before anything else.").choices(["Low", "Medium", "High", "Ultra"])
	_row(&"fov", "Field of view", "How much you see at once. Higher feels faster; lower is calmer.").slider(70, 115, 1, func(v: float) -> String: return "%d°" % v)
	_row(&"brightness", "Brightness", "Raise it until you can just make out shapes in unlit rooms. It is supposed to be dark.").slider(0.7, 1.6, 0.05)
	_row(&"fullscreen", "Display").choices(["Window", "Full screen"], [false, true])
	_row(&"vsync", "Vertical sync", "Stops tearing. Turn it off for the quickest possible mouse.").toggle()
	_row(&"fps_limit", "Frame limit").choices(["None", "60", "90", "120", "144", "240"], [0, 60, 90, 120, 144, 240])
	_section("Detail")
	_row(&"scale", "Render scale", "Draws the world smaller and sharpens it up. The biggest single saving.").slider(0.5, 1.0, 0.05)
	_row(&"sdfgi", "Bounced light", "Light that spills from lamps on to nearby walls.").toggle()
	_row(&"volumetrics", "Volumetric fog", "Beams and haze that catch your lamp.").toggle()
	_row(&"ssr", "Wet reflections").toggle()
	_row(&"ssao", "Contact shadows").toggle()
	_row(&"shadows", "Shadow quality").choices(["Low", "Medium", "High", "Ultra"])
	_row(&"antialiasing", "Edge smoothing").choices(["Off", "Fast", "Good", "Best"])

func _sound() -> void:
	_row(&"volume_master", "Everything").slider(0, 1, 0.05)
	_row(&"volume_sfx", "Effects", "Footsteps, weapons and what is behind you. Headphones help more than any setting here.").slider(0, 1, 0.05)
	_row(&"volume_ambience", "Ambience").slider(0, 1, 0.05)
	_row(&"volume_music", "Music").slider(0, 1, 0.05)
	_row(&"volume_voice", "Voices").slider(0, 1, 0.05)

func _aim() -> void:
	_section("Mouse")
	_row(&"mouse_sensitivity", "Mouse speed").slider(0.1, 4.0, 0.05, func(v: float) -> String: return "%.2f" % v)
	_section("Controller")
	_row(&"pad_sensitivity_x", "Turn speed").slider(0.3, 2.5, 0.05, func(v: float) -> String: return "%.2f" % v)
	_row(&"pad_sensitivity_y", "Look up and down speed").slider(0.3, 2.5, 0.05, func(v: float) -> String: return "%.2f" % v)
	_row(&"aim_assist", "Aim assist", "The reticle slows over a target, is carried along with it, and turns red when a shot will hit. Full strength plays like Halo. Only ever on the controller.").slider(0, 1, 0.05)
	_row(&"rumble", "Vibration").slider(0, 1, 0.05)
	_row(&"pad_curve", "Stick response", "Low is even all the way. High gives fine control near the middle and speed at the edge.").slider(1.0, 3.0, 0.1, func(v: float) -> String: return "%.1f" % v)
	_row(&"dead_zone", "Dead zone", "Raise it if the view drifts by itself.").slider(0.02, 0.35, 0.01)
	_section("Both")
	_row(&"aim_sensitivity", "Speed while aiming").slider(0.3, 1.5, 0.05)
	_row(&"invert_y", "Invert up and down").toggle()
	_row(&"toggle_aim", "Aim").choices(["Hold", "Press"], [false, true])
	_row(&"toggle_sprint", "Sprint", "On a controller sprint is always a press.").choices(["Hold", "Press"], [false, true])
	_row(&"toggle_crouch", "Crouch").choices(["Hold", "Press"], [false, true])

func _buttons() -> void:
	_row(&"pad_layout", "Controller layout", "Halo: right trigger fires, left trigger throws a flare, B strikes, X reloads and uses, Y changes weapon, left stick crouches, right stick zooms, left bumper sprints and dashes, right bumper is the grapple.\n\nModern: left trigger aims, left stick sprints, B crouches, right stick strikes.").choices(["Halo", "Modern"])
	_rows.add_child(space(10))
	for id: String in Controls.TABLE:
		if StringName(id) in Controls.FIXED:
			continue
		var r := BindRow.new(StringName(id))
		r.focus_entered.connect(func() -> void: _hint.text = "Select it, then press the key or button you want. Whatever used it before takes the old one.\n\nEsc or Menu keeps things as they are.")
		r.listening.connect(func(on: bool) -> void:
			await get_tree().process_frame
			_listening = on)
		_rows.add_child(r)
	_rows.add_child(space(10))
	_rows.add_child(button("Put everything back", Settings.reset_bindings, true, 22))

func _comfort() -> void:
	_row(&"subtitles", "Subtitles").toggle()
	_row(&"subtitle_size", "Subtitle size").slider(0.8, 1.8, 0.1)
	_row(&"colour_safe", "Hit marks", "Weak-point hits use blue and a different shape instead of relying on orange.").choices(["Standard", "Colour-safe"], [false, true])
	_row(&"reduce_motion", "Reduce motion", "No view tilt, no landing dip, no rush lines, far less shake.").toggle()
	_row(&"shake", "Screen shake").slider(0, 1, 0.05)
	_row(&"head_bob", "Head bob").slider(0, 1, 0.05)
