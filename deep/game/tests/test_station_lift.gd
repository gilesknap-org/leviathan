extends "res://tests/test_kettle.gd"
# The lift between Station Nine and the Kettle, in the levels themselves: up from the landing, round Station Nine, and down again
# into the story, which has stood still.

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_station_lift.json"
	SaveFile.erase()
	Game.new_game(Tuning.STANDARD)
	Game.openings["l1_station"] = true
	await settle()
	for flag: String in ["l1_gun", "l1_breakers", "l1_live", "l1_power", "l1_gallery", "l1_lift", "kettle_scratch"]:
		Game.flags[flag] = true
	Game.loadout.give_weapon(&"rivet_gun")
	Game.note_cleared(&"l1_station", Vector2i.ZERO)
	Game.openings["kettle"] = true
	Game.save()
	Game.next_level()
	await settle()
	for time in 2:
		await _there_and_back()
	SaveFile.erase()
	SaveFile.path = old
	Game.looking = {}
	Game.behind = {}
	Game.step = 0
	return bad

func _there_and_back() -> void:
	var kettle := Game.level as Level
	check(kettle.level_id == &"kettle" and Game.looking.is_empty() and Game.step == 1, "the story is not in the Kettle")
	var goal := Game.objective
	var lift := kettle.get_node("ToStation") as WayBack
	await walk(kettle as Kettle, "to the lift", [Vector2(3, 9.6), Vector2(3, 12), Vector2(4.4, 13.7)])
	await _use(kettle, lift)
	var station := Game.level as Level
	check(station.level_id == &"l1_station" and Game.looking, "the lift does not lead to Station Nine but to %s" % Game.level_id)
	if station.level_id != &"l1_station":
		return
	station.player.invulnerable = true
	var data := SaveFile.read()
	check(data.level == "kettle" and data.checkpoint == "Play/StopDoor" and int(data.step) == 1, "the save left the Kettle")
	await get_tree().create_timer(1.0).timeout
	var lever := station.get_node("Play/LiftSwitch") as Switch
	check(station.player.is_on_floor() and station.player.global_position.distance_to(lever.global_position) < 4.0, "not at the lift, but at %s" % station.player.global_position)
	check(Game.objective == goal and goal != "", "the story's objective is not shown: '%s'" % Game.objective)
	var mark := station.player.objective()
	check(mark and mark.get_parent() == lever, "the marker is at %s" % (station.get_path_to(mark) if mark else "nothing"))
	# This Marlow has fought nobody, and they are all still there
	check(not station.peace and station.get_node_or_null("Play/ArchStalker/Stalker0") != null, "whoever was run past has gone")
	station.player.place(Transform3D(Basis.IDENTITY, Vector3(2.6, -23.95, -101.0)))
	await _use(station, lever)
	kettle = Game.level as Level
	check(kettle.level_id == &"kettle" and Game.looking.is_empty() and Game.step == 1 and Game.objective == goal, "the lift does not lead back into the story")
	check(kettle.player.global_position.distance_to(Vector3(3, 0, 8.9)) < 1.5, "not at the front door, but at %s" % kettle.player.global_position)
	check(SaveFile.read().level == "kettle", "the save is in %s" % SaveFile.read().level)

## As a player does it: look at it, and hold the button for what is offered.
func _use(level: Level, what: Interactable) -> void:
	var player := level.player
	for i in 20:
		var way := what.use_point() - player.view.camera.global_position
		player.view.yaw = atan2(-way.x, -way.z)
		player.view.pitch = atan2(way.y, Vector2(way.x, way.z).length())
		await wait(0.1)
		if player.interact.target == what:
			break
	check(player.interact.target == what, "%s is not offered from %s, but %s" % [what.name, player.global_position, player.interact.target])
	hold(&"interact", true)
	for i in 100:
		await wait(0.05)
		if Game._busy:
			break
	hold(&"interact", false)
	await settle()
