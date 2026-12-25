extends Summary
# The end of the course: the certificate itself, in place of the usual page of figures.

const Tally := preload("res://levels/induction/tally.gd")
const PAPER := Color("efe5cb")
const INK := Color("22303c")
const RED := Color("b23420")

func _build() -> void:
	can_back = false
	footer = "{ui_accept} Go on"
	backdrop(0.72, 4.0)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	middle.offset_bottom = -70
	add_child(middle)
	var page := VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 26)
	middle.add_child(page)
	page.add_child(_paper())
	var on := button(InductionWords.GO_ON, _go_on, true, 30)
	on.custom_minimum_size.x = 420
	on.size_flags_horizontal = SIZE_SHRINK_CENTER
	page.add_child(on)
	_leave = button("Return to title screen", func() -> void:
		close()
		Game.to_title())
	_leave.size_flags_horizontal = SIZE_SHRINK_CENTER
	_leave.hide()
	page.add_child(_leave)

func _paper() -> Control:
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size = Vector2(1080, 640)
	sheet.add_theme_stylebox_override(&"panel", Look.box(PAPER, Vector4(24, 24, 24, 24), RED, Vector4(10, 10, 10, 10)))
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override(&"panel", Look.box(Color(PAPER, 0.0), Vector4(56, 30, 56, 26), INK, Vector4(2, 2, 2, 2)))
	sheet.add_child(inner)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 10)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(lines)
	_write(lines, InductionWords.CERTIFICATE.company, 22, INK, &"SemiBold", 8)
	_write(lines, InductionWords.CERTIFICATE.title, 54, RED, &"Heavy")
	_write(lines, InductionWords.CERTIFICATE.who, 24, INK)
	_write(lines, InductionWords.CERTIFICATE.names, 62, INK, &"Heavy")
	_write(lines, InductionWords.CERTIFICATE.what, 24, INK)
	if InductionPhoto.picture:
		lines.add_child(_photograph(InductionPhoto.picture))
	lines.add_child(space(8))
	var figures := HBoxContainer.new()
	figures.alignment = BoxContainer.ALIGNMENT_CENTER
	figures.add_theme_constant_override(&"separation", 70)
	lines.add_child(figures)
	var tally := level.get_node_or_null(^"Tally") as Tally
	var falls: Array = tally.falls if tally else [0, 0]
	var start: Dictionary = Game.level_starts.get(String(level.level_id), {})
	for figure: Array in [[InductionWords.CERTIFICATE.time, clock(Game.seconds - float(start.get("seconds", 0.0)))],
			[InductionWords.CERTIFICATE.fell % "Marlow", str(falls[0])], [InductionWords.CERTIFICATE.fell % "Moss", str(falls[1])]]:
		var both := VBoxContainer.new()
		_write(both, figure[1], 40, INK, &"SemiBold")
		_write(both, figure[0], 20, Color(INK, 0.75))
		figures.add_child(both)
	lines.add_child(space(8))
	_write(lines, InductionWords.CERTIFICATE.valid, 24, RED, &"SemiBold")
	return sheet

func _write(to: Control, text: String, size_: int, ink: Color, weight := &"Regular", tracking := 0) -> void:
	var l := Look.label(text, size_, ink, weight, tracking)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	to.add_child(l)

func _photograph(picture: Texture2D) -> Control:
	var mount := PanelContainer.new()
	mount.size_flags_horizontal = SIZE_SHRINK_CENTER
	mount.add_theme_stylebox_override(&"panel", Look.box(Color("fffaf0"), Vector4(12, 12, 12, 12), Color(INK, 0.35), Vector4(1, 1, 1, 1)))
	var view := TextureRect.new()
	view.texture = picture
	view.custom_minimum_size = Vector2(373, 280)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mount.add_child(view)
	return mount
