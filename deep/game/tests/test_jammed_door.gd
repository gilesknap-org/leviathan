extends Node
# Station Nine's canteen door: jammed without the spanner, levered with it, and no trouble to anybody who is past it already.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func begin(flags: Dictionary, state := {}, armed := false) -> Level:
	Game.flags = flags
	Game.objective = ""
	Game.checkpoint_id = "none"
	Game.reached = ["l1_station"]  # else the level hands out its tester's loadout
	Game.level_id = &"l1_station"
	Game.level_states = {"l1_station": state} if state else {}
	Game.loadout = Loadout.new()
	if armed:
		Game.loadout.give_weapon(&"spanner")
	get_tree().change_scene_to_file("res://levels/l1_station/l1_station.tscn")
	for i in 30:
		await get_tree().physics_frame
	return Game.level

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_jammed.json"
	SaveFile.erase()
	Settings.volatile = true
	var level := await begin({"l1_inside": true})
	var door := level.find_child("DoorHub", true, false) as JammedDoor
	var handle: Interactable = door._handles[0]
	check(door.locked() and handle.hold_time == 0.0 and "{interact}" not in door.prompt_text(), "it is not jammed for empty hands: %s" % door.prompt_text())
	handle.use(level.player)
	check(not door.is_open and Game.objective == door.tried_objective, "trying it says nothing of a lever: %s" % Game.objective)
	check(not door.yields(), "something hunting could open it")
	var mark := level.player.objective()
	check(mark != null and mark.name == &"MarkSpanner", "the pointer does not lead to the spanner")
	(level.find_child("Spanner", true, false) as Pickup).take(level.player)
	check(Game.objective == "Lever open the canteen door", "with the spanner taken: %s" % Game.objective)
	check(handle.hold_time > 0.5 and "Hold {interact}" in door.prompt_text(), "the spanner does not lever it: %s" % door.prompt_text())
	mark = level.player.objective()
	check(mark != null and mark.name == &"MarkCanteen", "the pointer does not lead back to the door")
	var kept := level.save_state()
	handle.use(level.player)
	check(door.is_open and handle.hold_time == 0.0, "it did not give")
	# Dead, and back at the reception's own save: flags and state of that moment
	level = await begin({"l1_inside": true, "l1_armed": true}, kept, true)
	door = level.find_child("DoorHub", true, false) as JammedDoor
	check(door.jammed() and door.has_tool(), "after a reload the spanner is of no use")
	# Old saves: past the door, with and without the spanner, the door shut behind them
	for armed: bool in [true, false]:
		level = await begin({"l1_inside": true, "l1_hub": true}, {}, armed)
		door = level.find_child("DoorHub", true, false) as JammedDoor
		check(not door.locked(), "an old save past the door is shut in, spanner %s" % armed)
		mark = level.player.objective()
		check(mark != null and mark.name not in [&"MarkSpanner", &"MarkCanteen"], "an old save is sent back, spanner %s" % armed)
		if not armed:
			Game.objective = "Three"
			(level.find_child("Spanner", true, false) as Pickup).take(level.player)
			check(Game.objective == "Three", "the spanner taken late changes the objective to %s" % Game.objective)
	SaveFile.erase()
	SaveFile.path = old
	return bad
