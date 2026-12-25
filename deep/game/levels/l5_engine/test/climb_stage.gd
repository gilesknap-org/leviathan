extends Node
# See climb.gd.

func play(args: PackedStringArray) -> void:
	var a := Array(args).map(func(s: String) -> Vector3: return Vector3(s.get_slice(",", 0).to_float(), s.get_slice(",", 1).to_float(), s.get_slice(",", 2).to_float()))
	Settings.volatile = true
	SaveFile.path = "user://climb_l5.json"
	Game.set_flag(&"l5_through")
	Game.set_flag(&"l5_seen")
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 30:
		await get_tree().physics_frame
	var level := Game.level as Level
	var player := level.player
	player.invulnerable = true
	for n: Node in level.find_children("*", "EncounterZone", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for e: Node in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	var bot := Bot.new()
	bot.setup(player, &"competent", 1)
	bot._query.navigation_layers = 7
	add_child(bot)
	for k in range(1, a.size()):
		player.global_position = a[k - 1] + Vector3.UP * 0.2
		player.velocity = Vector3.ZERO
		bot.goal = a[k]
		var spot := player.global_position
		var held := 0
		for i in 60 * 60:
			await get_tree().physics_frame
			if i % 60 == 30:
				print("CLIMB %2ds at %s, next %s, floor %s wall %s, wants %s" % [i / 60, player.global_position.snapped(Vector3.ONE * 0.01), bot._path[0].snapped(Vector3.ONE * 0.01) if bot._path else null, player.is_on_floor(), player.is_on_wall(), Vector2(player.velocity.x, player.velocity.z).snapped(Vector2.ONE * 0.1)])
			if player.global_position.distance_to(a[k]) < 1.6:
				print("CLIMB there in %.1f s" % (i / 60.0))
				break
			held = held + 1 if player.global_position.distance_to(spot) < 0.3 else 0
			if held == 0:
				spot = player.global_position
			if held == 150:
				var space := player.get_world_3d().direct_space_state
				for deg in range(0, 360, 45):
					var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(deg))
					var line := ""
					for h: float in [0.15, 0.5, 1.0, 1.7]:
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * h, player.global_position + Vector3.UP * h + way * 1.2, Layers.WORLD))
						line += "  %.1f m up: %s" % [h, "%s %.2f" % [hit.collider.name, hit.position.distance_to(player.global_position + Vector3.UP * h)] if hit else "free"]
					print("CLIMB   held, way %s%s" % [way.snapped(Vector3.ONE * 0.1), line])
				break
