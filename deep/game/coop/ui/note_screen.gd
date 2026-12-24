class_name CoopNoteScreen extends Screen
# Something the player should know, and one button.

var text := ""

static func about(what: String) -> CoopNoteScreen:
	var out := CoopNoteScreen.new()
	out.text = what
	return out

func _build() -> void:
	backdrop(0.78, 3.5)
	var box := column(8)
	box.set_anchors_preset(PRESET_CENTER)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BOTH
	box.custom_minimum_size.x = 760
	add_child(box)
	var l := Look.label(text, 30, Look.BONE, &"Light")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	box.add_child(space(18))
	box.add_child(button("All right", close))
