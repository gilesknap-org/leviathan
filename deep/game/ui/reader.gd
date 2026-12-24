class_name Reader extends Screen
# A page of found writing held up to the light.

var title := ""
var text := ""

func _build() -> void:
	footer = "{ui_accept} Put it down"
	backdrop(0.5, 2.5)
	var page := PanelContainer.new()
	var paper := Look.box(Color("cfc6ad"), Vector4(74, 62, 74, 70))
	paper.shadow_color = Color(0, 0, 0, 0.6)
	paper.shadow_size = 40
	page.add_theme_stylebox_override(&"panel", paper)
	page.set_anchors_preset(PRESET_CENTER)
	page.grow_horizontal = GROW_DIRECTION_BOTH
	page.grow_vertical = GROW_DIRECTION_BOTH
	page.custom_minimum_size = Vector2(820, 560)
	page.rotation = deg_to_rad(-0.7)
	page.focus_mode = FOCUS_ALL
	add_child(page)
	var box := column(20)
	page.add_child(box)
	box.add_child(Look.label(title.to_upper(), 24, Color("3a2f22"), &"SemiBold", 2))
	box.add_child(Look.rule(Color("3a2f22", 0.5), 2))
	var words := Look.label(text, 27, Color("241d15"))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 670
	words.add_theme_constant_override(&"line_spacing", 9)
	box.add_child(words)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"fire"):
		get_viewport().set_input_as_handled()
		Sfx.play(&"paper")
		close()
	else:
		super(event)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		accept_event()
		close()
