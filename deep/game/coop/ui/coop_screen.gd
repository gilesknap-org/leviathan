class_name CoopScreen extends Screen
# Two players, from the title: host a game, or join one found on the home network.

func _build() -> void:
	var menu := _menu("Two players", "On your home network")
	menu.add_child(_wide(button("Host a game", _host, true, 32)))
	menu.add_child(_note("You play Marlow. Your partner plays Moss. This PC saves your two-player game separately."))
	menu.add_child(space(10))
	menu.add_child(_wide(button("Join a game", func() -> void: push(CoopJoinScreen.new()), true, 32)))
	menu.add_child(_note("Both PCs need the same version. This PC has %s." % CoopBuild.id()))

func _host() -> void:
	var wrong := Coop.open_game()
	if wrong:
		push(CoopNoteScreen.about(wrong))
	else:
		push(CoopLobbyScreen.new())

func _menu(title: String, small: String) -> VBoxContainer:
	return make_menu(self, title, small)

static func make_menu(on: Screen, title: String, small: String) -> VBoxContainer:
	var menu := column(4)
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 1000
	menu.offset_top = 190
	on.add_child(menu)
	menu.add_child(on.heading(title, small))
	menu.add_child(space(36))
	return menu

static func _wide(b: Button) -> Button:
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 520
	return b

static func _note(text: String) -> Label:
	var l := Look.label(text, 21, Look.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func waiting(addresses: Array[String]) -> String:
	if addresses.is_empty():
		return "Waiting for a partner. No address found. Check your network connection."
	return "Waiting for a partner. Your address is %s." % " or ".join(addresses)

## What leaving for the title screen costs, in a solo game too.
static func exit_warning() -> String:
	if Coop.guest:
		return "Return to the title screen? You will leave the game. Marlow keeps the save."
	if Coop.link.other:
		return "Return to the title screen? Moss will be disconnected. Progress since the last checkpoint will be lost."
	return "Return to the title screen? Progress since the last checkpoint will be lost."

## The pause menu's co-op lines: who is here, how to find this game, and going on alone.
static func add_to_pause(on: Screen, menu: VBoxContainer) -> void:
	if Coop.link.other:
		menu.add_child(_note("%s is with you. The game keeps running while this menu is open." % Coop.partner_name()))
	elif Coop.host:
		menu.add_child(_note(waiting(CoopLan.mine())))
		if Coop.paired and not Coop.tale.needs_two() and not Coop.cleared():
			menu.add_child(on.button("Carry on alone", func() -> void:
				if not Coop.tale.is_layered():
					on.close()
					Coop.tale.go_alone()
					return
				on.confirm("Restart from the last checkpoint alone? You lose progress since then.", "Carry on", func() -> void:
					on.close()
					Coop.tale.go_alone())))
	menu.add_child(space(8))
