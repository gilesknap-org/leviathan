class_name ToolsScreen extends Screen
# The two-player tools and their buttons, from the pause menu of a game that has them. The words are those of Journal, Hints.

static func wanted() -> bool:
	return is_instance_valid(CoopLine.current)

func _build() -> void:
	backdrop(0.78, 3.5)
	var menu := column(12)
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 1300
	menu.offset_top = 110
	add_child(menu)
	menu.add_child(heading("Two-player tools"))
	for part: String in ["line", "forks"]:
		if part not in HowTo.parts():
			continue
		menu.add_child(space(14))
		menu.add_child(Look.label(HowTo.PARTS[part][0].to_upper(), 15, Look.AMBER, &"SemiBold", 3))
		for text: String in HowTo.lines(part):
			var l := PromptLabel.new()
			l.set_text(text, 26)
			menu.add_child(l)
	menu.add_child(space(14))
	menu.add_child(button("Back", close))
