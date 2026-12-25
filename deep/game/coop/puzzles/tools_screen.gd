class_name ToolsScreen extends Screen
# The two-player tools and their buttons, from the pause menu of a game that has them. How to do things, never what to do.

const LINE := ["Tap {grapple} to clip on.", "Press {crouch} on the ground to brace.", "Hold {grapple} to climb.",
	"Brace yourself. Pull back to haul in the line. Push forward to let it out.",
	"Aim clear and tap {grapple} twice to unclip while anyone’s hanging."]
const FORKS := ["Aim at a frill and press {melee} to strike your fork.", "Face each other and both hold {interact} to swap forks."]

static func wanted() -> bool:
	return is_instance_valid(CoopLine.current)

func _build() -> void:
	backdrop(0.78, 3.5)
	var menu := column(12)
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 1300
	menu.offset_top = 150
	add_child(menu)
	menu.add_child(heading("Two-player tools"))
	menu.add_child(space(24))
	_part(menu, "THE LINE", LINE)
	if Game.level and Game.level.has_node(^"ForkBox"):
		menu.add_child(space(14))
		_part(menu, "THE FORKS", FORKS)
	menu.add_child(space(24))
	menu.add_child(button("Back", close))

func _part(menu: Control, title: String, lines: Array) -> void:
	menu.add_child(Look.label(title, 15, Look.AMBER, &"SemiBold", 3))
	for text: String in lines:
		var l := PromptLabel.new()
		l.set_text(text, 26)
		menu.add_child(l)
