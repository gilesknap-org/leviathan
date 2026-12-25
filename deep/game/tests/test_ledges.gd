extends Node
# Pushing at a table from the bench beside it gets you onto the table, and you can always jump.

var bad: Array[String] = []

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	var steel := StandardMaterial3D.new()
	arena.solid(Vector3(20, 1, 20), Vector3(100, -0.5, 0), steel)
	# table_mess, as the kit has it.
	arena.solid(Vector3(2, 0.765, 0.77), Vector3(100, 0.3825, 0), steel)
	arena.solid(Vector3(2, 0.465, 0.28), Vector3(100, 0.2325, 0.62), steel)
	arena.solid(Vector3(2, 0.465, 0.28), Vector3(100, 0.2325, -0.62), steel)
	await get_tree().physics_frame
	var player := arena.player
	player.controlled = true
	for turn: float in [0.0, 25.0, 50.0]:
		for z: float in [0.6, 0.74, 0.85]:
			player.place(Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(100, 0.48, z)))
			for i in 20:
				await get_tree().physics_frame
			Input.action_press(&"move_forward")
			var highest := 0.0
			var grounded := 0
			for i in 45:
				await get_tree().physics_frame
				grounded += int(player.motor.on_ground)
				highest = maxf(highest, player.global_position.y)
			var from := player.global_position.y
			var top := from
			Input.action_press(&"jump")
			for i in 24:
				await get_tree().physics_frame
				top = maxf(top, player.global_position.y)
			Input.action_release(&"jump")
			Input.action_release(&"move_forward")
			var where := "from a bench at %.2f, facing %.0f degrees off the table" % [z, turn]
			if grounded < 20 or highest < 0.75:
				bad.append("%s: on the ground for %d ticks of 45, got up to %.2f" % [where, grounded, highest])
			if top - from < 0.9:
				bad.append("%s: a jump of %.2f" % [where, top - from])
	arena.queue_free()
	return bad
