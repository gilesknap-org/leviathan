class_name TalkPoint extends Interactable
# The press that starts a conversation, and moves it on.

var survivor: Survivor

func can_use(player: Player) -> bool:
	if not super(player) or survivor.startled or Story.in_cutscene:
		return false
	return not Chat.busy() or Chat.current.partner == survivor

func prompt(player: Player) -> String:
	return "{interact} Go on" if Chat.busy() or Coop.guest and survivor.speaking() else super(player)

func _use(player: Player) -> void:
	survivor.talk(player)
