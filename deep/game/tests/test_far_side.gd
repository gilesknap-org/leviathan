extends Node
# A shot into the chest is no hit on what clings to the back, but the back itself still counts.

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.difficulty = Tuning.STANDARD
	Game.reached = ["x"]
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	for i in 3:
		await get_tree().physics_frame
	var host: Enemy = arena.spawn(&"host", Vector3(0, 0.05, 6), false)
	for i in 10:
		await get_tree().physics_frame
	var share := {}
	for side: String in ["front", "back"]:
		var dir := host.forward() * (-1.0 if side == "front" else 1.0)
		var back := 0
		for i in 200:
			var off := Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))
			var from := host.aim_point() - dir * 6.0 + off
			var ray := PhysicsRayQueryParameters3D.create(from, from + dir * 12.0, Layers.HITBOX)
			ray.collide_with_areas = true
			var space := host.get_world_3d().direct_space_state
			var found := space.intersect_ray(ray)
			if found and arena.player.arsenal.gun._soft_spot(space, found.collider, found.position, dir).part in [&"parasite", &"weak"]:
				back += 1
		share[side] = back / 2.0
	if share.front > 5.0:
		bad.append("%d%% of chest shots count as hits on the back" % share.front)
	if share.back < 20.0:
		bad.append("only %d%% of shots at the back find the parasite" % share.back)
	Game.reached = []
	arena.queue_free()
	await get_tree().physics_frame
	return bad
