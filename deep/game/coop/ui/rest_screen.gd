class_name CoopRestScreen extends Screen
# After the last chapter there is for two so far. Marlow takes both back to the page where a game is chosen.

const TITLE := "%s complete"
const TEXT := "That’s as far as you can go together for now. If the next chapter opens to two players, choose Continue to pick up here with all your gear."

## What went wrong with saving, if anything did.
var trouble := ""

func _build() -> void:
	can_back = false
	footer = "{ui_accept} Select"
	_backdrop = ColorRect.new()
	_backdrop.color = Color.BLACK
	_backdrop.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_backdrop)
	var menu := CoopScreen.make_menu(self, TITLE % Game.title_of(Game.level_id), "Two players")
	var text := Look.label(TEXT, 28, Look.BONE, &"Light")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(text)
	menu.add_child(space(36))
	if Coop.guest:
		menu.add_child(CoopScreen._note("Waiting for Marlow to take you both back to the lobby…"))
		menu.add_child(space(12))
		menu.add_child(CoopScreen._wide(button("Leave the game", func() -> void:
			# It is lit already when the card comes up, and somebody may still be pressing.
			confirm(CoopScreen.exit_warning(), "Leave", func() -> void:
				close()
				Game.to_title()))))
	else:
		menu.add_child(CoopScreen._wide(button("Return to the lobby together", Coop.tale.go_home, true, 32)))

func _ready() -> void:
	super()
	if trouble:
		complain(trouble)
