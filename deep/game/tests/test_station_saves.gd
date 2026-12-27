extends Node
# Station Nine, from saves in which a lever is up and nobody had counted it: they mend themselves, and a sound one is left alone.

const Kept := preload("res://tests/test_kept_places.gd")
const UP := {l1_inside = true, l1_armed = true, l1_hub = true, l1_door = true, l1_sump = true, l1_dorms = true, l1_shop = true, l1_tunnel = true}

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array[String]:
	Settings.volatile = true
	var old := SaveFile.path
	SaveFile.path = "user://test_station.json"
	SaveFile.erase()
	var level_id := Game.level_id
	var completed := Game.completed.duplicate(true)
	var home: Node = Kept.new()
	add_child(home)
	const PATH := "res://levels/l1_station/l1_station.tscn"
	Game.level_id = &"l1_station"
	await home.open(PATH, UP, "Play/CheckSafe")
	await home.ticks(20)
	check(Game.flag(&"l1_breakers") == true, "three breakers up are not counted")
	check(Game.objective.begins_with("Throw the main switch"), "it says '%s'" % Game.objective)
	check((home.place.find_child("DoorBridge") as Door).is_open, "the short way back is shut")
	await home.close()

	var two := UP.duplicate()
	two.erase("l1_tunnel")
	await home.open(PATH, two, "Play/CheckSafe")
	Game.objective = "as it was"
	await home.ticks(20)
	check(not Game.flag(&"l1_breakers"), "two breakers count for three")
	check(Game.flag(&"l1_second") == true, "two breakers up are not counted")
	await home.close()

	var all := UP.merged({l1_breakers = true, l1_second = true, l1_power = true, l1_awake = true, l1_pumps_clear = true, puzzle_boiler = true, l1_shaft = true,
		l1_gallery = true, l1_lift = true})
	await home.open(PATH, all, "Play/CheckLift")
	await home.ticks(20)
	check(not home.place.finished, "the lift goes with its lever down")
	var lever: Switch = home.place.find_child("LiftSwitch")
	var key := lever.save_key()
	await home.close()
	await home.open(PATH, all, "Play/CheckLift", {l1_station = {items = {key: true}}})
	await home.ticks(20)
	check(home.place.finished, "the lift stands still with its lever up")
	await home.close()
	# The summary at the end of a chapter stops the world.
	get_tree().paused = false
	Game.level_id = level_id
	Game.completed = completed
	SaveFile.erase()
	SaveFile.path = old
	return bad
