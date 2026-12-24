class_name CoopHelp extends Interactable
# On a fallen partner: hold to help them up.

func _ready() -> void:
	super()
	hold_time = CoopPeople.HELP_TIME
	extra_reach = CoopPeople.HELP_REACH - PlayerInteract.REACH

func can_use(player: Player) -> bool:
	var who := get_parent() as CoopPartner
	return who.down and Coop.mine(player) and Coop.people.present()

func prompt(_player: Player) -> String:
	return "Hold {interact} to help %s up" % Coop.partner_name()
