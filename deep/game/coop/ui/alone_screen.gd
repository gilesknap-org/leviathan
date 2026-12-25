class_name CoopAloneScreen extends Screen
# The host is alone in a level that takes two. Wait for the partner, or go; it closes by itself when they are back.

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
	box.add_child(Look.label("Moss is not here", 48, Look.BONE, &"Light"))
	box.add_child(CoopScreen._note("This chapter takes two. Your progress is saved at the last checkpoint."))
	box.add_child(CoopScreen._note("To rejoin, Moss can choose Two players, then Join a game."))
	box.add_child(CoopScreen._note(CoopScreen.waiting(CoopLan.mine())))
	box.add_child(space(18))
	box.add_child(button("Wait for Moss", close))
	box.add_child(button("Return to title screen", func() -> void:
		close()
		Game.to_title()))
	Coop.partner_joined.connect(close)
