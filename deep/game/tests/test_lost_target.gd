extends Node
# Whoever is hunted may be taken out of the world without dying first. The hunter lets go of them, and goes looking.

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	for i in 5:
		await get_tree().physics_frame
	# Nobody else to go for
	arena.player.remove_from_group(&"combatant")
	var skitter: Enemy = arena.spawn(&"skitter", Vector3(0, 0.05, 6), false)
	var prey := Node3D.new()
	arena.add_child(prey)
	for i in 5:
		await get_tree().physics_frame
	skitter.alert(prey.global_position, false)
	skitter.senses.target = prey
	skitter.senses.visible = true
	prey.free()
	var at_once: Variant = skitter.senses.target
	if typeof(at_once) != TYPE_NIL and not is_instance_valid(at_once):
		bad.append("what is gone is still given as the target")
	for i in 30:
		await get_tree().physics_frame
	var later: Variant = skitter.senses.target
	if later != null or not is_instance_valid(later) and typeof(later) != TYPE_NIL:
		bad.append("half a second later it is still the target")
	if skitter.senses.visible:
		bad.append("and still in view")
	skitter.call(&"in_beam")
	for i in 150:
		await get_tree().physics_frame
	if skitter.state == Enemy.State.HUNT:
		bad.append("it goes on hunting nobody")
	Game.reached = []
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await get_tree().physics_frame
	return bad
