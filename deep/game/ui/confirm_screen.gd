class_name ConfirmScreen extends Screen

var question := ""
var yes := "Yes"
var action: Callable

func _build() -> void:
	backdrop(0.78, 3.5)
	var box := column(8)
	box.set_anchors_preset(PRESET_CENTER)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BOTH
	box.custom_minimum_size.x = 620
	add_child(box)
	var l := Look.label(question, 32, Look.BONE, &"Light")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	box.add_child(space(18))
	box.add_child(button("No", close))
	box.add_child(button(yes, func() -> void:
		close()
		action.call()))
