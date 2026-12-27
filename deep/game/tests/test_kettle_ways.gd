extends "res://tests/test_station_lift.gd"
# Back up the staff stairs to the Heights and down by the cable car to the Workings, and up again in its cabin, in the levels
# themselves. The story stands in the Workings meanwhile.

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_kettle_ways.json"
	SaveFile.erase()
	Game.openings["l1_station"] = true
	Game.new_game(Tuning.STANDARD)
	await settle()
	Game.flags[&"heights_paid"] = true
	Game.openings.merge({"kettle": true, "heights": true, "l2_workings": true}, true)
	for id: StringName in [&"l1_station", &"kettle", &"heights", &"kettle"]:
		Game.note_cleared(id, Vector2i.ZERO)
	Game.start_level(&"l2_workings", 4)
	await settle()
	var workings := Game.level as Level
	workings.player.invulnerable = true
	check(Game.checkpoint_id == "CheckCar", "nothing is kept in the cable car, but %s" % Game.checkpoint_id)
	check((workings.hud as Hud)._said[0] == "THE WORKINGS", "the title does not come up, but '%s'" % (workings.hud as Hud)._said[0])
	var goal := Game.objective
	await _go(workings, "BackToKettle", "to go up to the Kettle")
	var k := kettle()
	check(k != null and k.visit == 3 and Game.looking, "the cabin does not go up to the Kettle but to %s" % Game.level_id)
	if k:
		check(k.player.global_position.distance_to(Vector3(-8.4, 0, 6.7)) < 1.2, "not beside the cable car, but at %s" % k.player.global_position)
		check(Game.objective == goal, "in the Kettle one is told to: %s" % Game.objective)
		await walk(k, "in from the cable car and out again", [Vector2(-6.0, 6.7), Vector2(-4.0, 6.7), Vector2(-6.0, 6.7), Vector2(-8.2, 6.4)])
		await _go(k, "BackToWorkings", "to go down to the Workings")
		check(Game.level_id == &"l2_workings" and Game.looking.is_empty() and Game.checkpoint_id == "CheckCar", "the car does not go back into the story but to %s, %s" % [Game.level_id, Game.checkpoint_id])
		await _go(Game.level as Level, "BackToKettle", "to go up to the Kettle")
		k = kettle()
		k.player.place(Transform3D(Basis.IDENTITY, Vector3(10.8, 0.65, -6.0)))
		await _go(k, "BackToHeights", "to go up to Halden Heights")
		check(Game.level_id == &"heights" and String(Game.looking.get("level", "")) == "l2_workings", "the stairs do not go up to the Heights but to %s" % Game.level_id)
		# Up by the hoist and down by the car: out of the car, not of the hoist
		await Game.back_to_story()
		await settle()
		workings = Game.level as Level
		workings.player.invulnerable = true
		(workings.find_child("KettleHoist", true, false) as Interactable).use(workings.player)
		await settle()
		k = kettle()
		check(k != null and Game.looking.get("checkpoint") != "CheckCar", "the hoist does not go up to the Kettle but to %s, from %s" % [Game.level_id, Game.looking.get("checkpoint")])
		await _go(k, "BackToWorkings", "to go down to the Workings")
		check(Game.level_id == &"l2_workings" and Game.checkpoint_id == "CheckCar", "up by the hoist, the car goes down to %s, %s" % [Game.level_id, Game.checkpoint_id])
	SaveFile.erase()
	SaveFile.path = old
	Game.looking = {}
	Game.behind = {}
	Game.step = 0
	return bad

func _go(level: Level, name_: String, says: String) -> void:
	var way := level.get_node(name_) as WayBack
	var out := -way.global_basis.z
	if level.player.global_position.distance_to(way.global_position) > 2.0:
		var spot := way.global_position + out * 1.1
		spot.y = level.player.global_position.y + 0.05
		level.player.place(Transform3D(Basis.IDENTITY, spot))
		await wait(0.6)
	check(way.prompt(level.player).contains(says), "%s says '%s'" % [name_, way.prompt(level.player)])
	await _use(level, way)
