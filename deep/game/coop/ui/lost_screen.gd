class_name CoopLostScreen extends Screen
# The host's game has gone. The guest may go on from the last checkpoint.

var _trouble := Look.label("", 21, Look.AMBER)

func _build() -> void:
	can_back = false
	footer = ""
	backdrop(0.8, 4.0)
	var box := column(8)
	box.set_anchors_preset(PRESET_CENTER)
	box.grow_horizontal = GROW_DIRECTION_BOTH
	box.grow_vertical = GROW_DIRECTION_BOTH
	box.custom_minimum_size.x = 760
	add_child(box)
	box.add_child(Look.label("Lost connection to Marlow", 48, Look.BONE, &"Light"))
	box.add_child(CoopScreen._note("To rejoin, choose Two players, then Join a game on the title screen."))
	box.add_child(space(18))
	if Coop.tale.can_carry_on():
		box.add_child(button("Carry on alone from the last checkpoint", _ask))
	box.add_child(button("Return to title screen", func() -> void:
		close()
		Game.to_title()))
	_trouble.hide()
	box.add_child(_trouble)

func _ask() -> void:
	if Coop.tale.would_replace():
		confirm("This PC already has a two-player save. Carrying on alone will replace it.", "Replace save", _carry_on)
	else:
		_carry_on()

func _carry_on() -> void:
	if Coop.tale.carry_on():
		close()
	else:
		_trouble.text = "Could not save. Check free space and try again."
		_trouble.show()
