extends Node
# Pushing at a table from the bench beside it gets you onto the table, and you can always jump.
# A wall is climbed onto its top, but not through a ceiling onto the roof.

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
	await _roof(arena, steel)
	await _next_room(arena, steel)
	arena.queue_free()
	return bad

## The same wall and the same jump off the same locker, in the open and then under a ceiling lower than the wall's top.
func _roof(arena: Level, steel: Material) -> void:
	const TOP := 4.24
	var player := arena.player
	arena.solid(Vector3(20, 1, 20), Vector3(200, -0.5, 0), steel)
	arena.solid(Vector3(4, 1.9, 2), Vector3(200, 0.95, 1.4), steel)
	arena.solid(Vector3(4, TOP, 3), Vector3(200, TOP / 2.0, -1.5), steel)
	for roofed: bool in [false, true]:
		if roofed:
			arena.solid(Vector3(8, 0.24, 8), Vector3(200, 4.12, 4.0), steel)
		player.place(Transform3D(Basis.IDENTITY, Vector3(200, 1.93, 1.0)))
		for i in 20:
			await get_tree().physics_frame
		Input.action_press(&"move_forward")
		Input.action_press(&"jump")
		var top := 0.0
		for i in 70:
			await get_tree().physics_frame
			top = maxf(top, player.global_position.y)
		Input.action_release(&"jump")
		Input.action_release(&"move_forward")
		if not roofed and top < TOP - 0.05:
			bad.append("a wall %.2f high was not climbed from a locker: got to %.2f" % [TOP, top])
		if roofed and top > 3.0:
			bad.append("climbed through a ceiling, to %.2f" % top)

## A step up behind a thin wall is climbed only where the wall is not.
func _next_room(arena: Level, steel: Material) -> void:
	var player := arena.player
	arena.solid(Vector3(20, 1, 20), Vector3(300, -0.5, 0), steel)
	arena.solid(Vector3(4, 1.2, 4), Vector3(300, 0.6, -2.02), steel)
	for walled: bool in [false, true]:
		if walled:
			arena.solid(Vector3(8, 6, 0.02), Vector3(300, 3, 0), steel)
		player.place(Transform3D(Basis.IDENTITY, Vector3(300, 0.05, 1.0)))
		for i in 20:
			await get_tree().physics_frame
		Input.action_press(&"move_forward")
		Input.action_press(&"jump")
		for i in 70:
			await get_tree().physics_frame
		Input.action_release(&"jump")
		Input.action_release(&"move_forward")
		var through := player.global_position.z < 0.0
		if through == walled:
			bad.append("climbed through a thin wall" if walled else "a step 1.2 high was not climbed")
