extends Node
# See perch.gd.

const HANDS := preload("res://levels/l5_engine/test/hands.gd")

func play(args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://perch_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	Game.set_flag(&"l5_seen")
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 40:
		await get_tree().physics_frame
	var player := (Game.level as Level).player
	player.invulnerable = true
	for n: Node in Game.level.find_children("*", "EncounterZone", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for a in args:
		var v := a.split_floats(",")
		var from := Vector3(v[0], v[1], v[2])
		var said: Array[String] = []
		for k in 8:
			player.velocity = Vector3.ZERO
			player.global_position = from + Vector3.UP * 0.15
			player.reset_physics_interpolation()
			for i in 30:
				await get_tree().physics_frame
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0)
			await HANDS.run(func() -> void: await get_tree().physics_frame, player, [from + way * 14.0], false, false, 4.0)
			for i in 40:
				await get_tree().physics_frame
			var here := player.global_position
			# Neither by hook nor crawling: 1 walked, 4 drops, ladders and lifts
			var path := HANDS.path(player, Vector3(0, 24, 49), 5)
			said.append("%s%s" % [here.snapped(Vector3.ONE * 0.1), "" if path and path[-1].distance_to(Vector3(0, 24, 49)) < 2.0 else " NO WAY BACK"])
		print("PERCH %s: %d of 8 ways lead back to the balcony: %s" % [a, said.filter(func(t: String) -> bool: return not "NO" in t).size(), said])
