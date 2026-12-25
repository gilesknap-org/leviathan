extends Node
# The Brood Mother between perches: a second climb takes over from the first, and dying ends it.

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)
	arena.player.invulnerable = true
	var brood: Brood = arena.spawn(&"brood", Vector3(9.5, 0.05, -2), false)
	var perches := brood.perches
	(perches.get_child(1) as Node3D).position.y = 5.0
	(perches.get_child(1) as Node3D).rotation_degrees.z = 90.0
	brood._climb(perches.get_child(2))
	await ticks(60)
	var was := brood.global_position
	brood._climb(perches.get_child(3))
	await ticks(2)
	if brood.global_position.distance_to(was) > 0.5:
		bad.append("a second climb begins %.1f m from where the first had got to" % brood.global_position.distance_to(was))
	await ticks(320)
	var end := (perches.get_child(3) as Node3D).global_position
	if brood._moving or brood.global_position.distance_to(end) > 0.3:
		bad.append("after two climbs she is %.1f m from the second perch" % brood.global_position.distance_to(end))
	brood._climb(perches.get_child(1))
	await ticks(110)
	var high := brood.global_position.y
	brood.phase = 3
	brood._change = 0.0
	brood.take_hit(Hit.make(99999, &"blast", arena.player, brood.global_position, Vector3.UP))
	await ticks(120)
	if brood.alive:
		bad.append("she did not die")
	elif high < 1.0 or brood.global_position.y > 0.4 or brood.global_basis.y.y < 0.95:
		bad.append("killed %.1f m up, she lies at %s, up is %s" % [high, brood.global_position, brood.global_basis.y])
	Game.reached = []
	Game.boss = null
	arena.queue_free()
	return bad
