class_name CoopLostScreen extends Screen
# The host's game has gone. The guest may go on from the last checkpoint.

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
	box.add_child(Look.label("Marlow is gone.", 48, Look.BONE, &"Light"))
	box.add_child(CoopScreen._note("The other PC has left the game or cannot be reached. To play together again, join it once more from the title screen."))
	box.add_child(space(18))
	if Coop.tale.can_carry_on():
		box.add_child(button("Carry on alone from the last checkpoint", func() -> void:
			close()
			Coop.tale.carry_on()))
	box.add_child(button("Leave to title", func() -> void:
		close()
		Game.to_title()))
