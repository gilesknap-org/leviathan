class_name CoopInteract extends PlayerInteract
# On the guest, using something means asking the host to.

func _use(thing: Node) -> void:
	if thing is CoopHelp:
		Coop.people.help()
	elif Coop.guest and not thing.is_in_group(&"coop_local"):
		Coop.people.use(thing)
	else:
		thing.use(player)
