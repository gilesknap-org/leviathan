extends Node
# The boiler door waits for the pump hall's last enemy: bury one in rock out of sight and see it brought back.

func play(_args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://siege_l1.json"
	SaveFile.erase()
	Game.level_id = &"l1_station"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/l1_station/l1_station.tscn")
	for i in 30:
		await get_tree().physics_frame
	Story.stop()
	for i in 90:
		await get_tree().physics_frame
	var level := Game.level as Level
	level.player.invulnerable = true
	level.player.global_position = Vector3(32, -3.8, -80)
	var zone := level.find_child("PumpFight", true, false) as EncounterZone
	zone.start()
	var buried: Enemy
	for i in 60 * 60:
		await get_tree().physics_frame
		if not buried:
			for e: Enemy in zone._alive:
				if is_instance_valid(e) and e.alive:
					buried = e
			if buried:
				buried.global_position = Vector3(50, -2, -40)
				print("SIEGE buried %s after %.1f s" % [buried.id, i / 60.0])
		elif buried.global_position.distance_to(Vector3(32, -4, -76)) < 17.0:
			print("SIEGE PASSED: back at %s after %.1f s" % [buried.global_position.snapped(Vector3.ONE * 0.1), i / 60.0])
			return
		elif i % 240 == 0:
			print("SIEGE %4.1f s at %s" % [i / 60.0, buried.global_position.snapped(Vector3.ONE * 0.1)])
	print("SIEGE FAILED")
