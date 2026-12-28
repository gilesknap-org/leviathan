extends "res://tests/test_order.gd"
# Back in a cleared level: the story place is safe whatever happens there, what is found counts once, and the ways lead back.

## The story as far as the third level, by finishing the two before it.
func play_on() -> void:
	walk([&"kettle", &"heights"])
	Game.new_game(Tuning.STANDARD)
	await settle()
	for i in 2:
		var level := Game.level as Level
		level.player.invulnerable = true
		Game.note_cleared(level.level_id, level.secrets())
		Game.save()
		Game.next_level()
		await settle()
	(Game.level.get_node("Checkpoint") as Checkpoint).activate()

func look(id: StringName) -> Level:
	await Game.go_through(id, "", "Checkpoint")
	await settle()
	return now_in(id)

func home(what: String) -> void:
	var level := now_in(&"heights")
	check(level != null and Game.looking.is_empty() and Game.step == 2 and Game.checkpoint_id == "Checkpoint", "%s: not back in the story" % what)
	if level:
		check(level.player.global_position.distance_to(Vector3(0, 0, 6)) < 1.6, "%s: not at the story's checkpoint" % what)

func saved(what: String) -> void:
	var data := SaveFile.read()
	check(data.level == "heights" and data.checkpoint == "Checkpoint" and int(data.turn) == 0 and data.chapter == "heights", "%s: the save stands in %s at %s" % [what, data.level, data.checkpoint])

func run() -> Array[String]:
	var old := SaveFile.path
	copies = "look"
	SaveFile.path = "user://test_look_around.json"
	SaveFile.erase()
	await play_on()
	_offered()
	await _visit()
	await _on_and_on()
	await _as_left()
	await _end_and_death()
	await _used_up()
	await _found_again()
	await _while_loading()
	await _again()
	await _half_way()
	_old_save()
	for entry: Dictionary in Game.LEVELS:
		DirAccess.remove_absolute("user://%s_%s.tscn" % [copies, entry.id])
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.looking = {}
	Game.behind = {}
	Game.step = 0
	return bad

func _offered() -> void:
	check(Game.leads_back(&"l1_station", "") and Game.leads_back(&"kettle", ""), "cleared levels are not open")
	check(not Game.leads_back(&"heights", "") and not Game.leads_back(&"l2_workings", ""), "a level that is not cleared is open")

## Who was killed stays dead and who was not is still there; a fight half done does not begin again.
func _as_left() -> void:
	var level := await look(&"kettle")
	var fight := level.get_node("Fight") as EncounterZone
	var one := level.get_node_or_null("Fight/Resident") as Enemy
	check(not level.peace and one != null and not fight.done, "whoever was run past is not there any more")
	if not one:
		return
	level.player.invulnerable = true
	fight.start()
	one._die(Hit.make(999.0, &"rivet", level.player, one.global_position, Vector3.FORWARD))
	await get_tree().create_timer(4.0).timeout
	check(fight.running and fight._alive.size() > 0, "the fight did not begin")
	var left := fight._alive.size()
	Game.back_to_story()
	await settle()
	home("out of a fight")
	for time: String in ["then", "after a death there"]:
		if time == "then":
			level = await look(&"kettle")
		else:
			await Game.retry()
			await settle()
			level = now_in(&"kettle")
		await get_tree().create_timer(0.3).timeout
		fight = level.get_node("Fight") as EncounterZone
		var there := fight.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.alive and not e.is_queued_for_deletion())
		check(level.get_node_or_null("Fight/Resident") == null, "%s: the dead are back" % time)
		check(fight.done and not fight.running, "%s: a fight half done begins again" % time)
		check(there.size() == left, "%s: %d were left alive, and %d are there" % [time, left, there.size()])
	Game.back_to_story()
	await settle()
	home("after the fight")

## Through one cleared level to the next and back the same way, the story kept throughout.
func _on_and_on() -> void:
	for go: Array in [[&"kettle", "heights"], [&"l1_station", "kettle"], [&"kettle", "heights"]]:
		await Game.go_through(go[0], "Checkpoint", "Checkpoint")
		await settle()
		check(now_in(go[0]) != null and Game.towards_story() == go[1], "in %s, the way to the story leads to '%s'" % [Game.level_id, Game.towards_story()])
		saved("in %s" % go[0])
	check(not Game.leads_back(&"heights", "NeverReached"), "the story can be entered where nobody has been yet")
	await Game.go_through(&"heights", "Checkpoint", "Checkpoint")
	await settle()
	home("there and back through two levels")

func _visit() -> void:
	Game.set_objective("Find the way on")
	var goal := Game.objective
	# As in a save from before the dead were counted
	Game.level_states.l1_station.erase("dead")
	var level := await look(&"l1_station")
	check(level != null, "looking round did not start")
	if not level:
		return
	level.player.invulnerable = true
	saved("on arrival")
	check(level.player.global_position.distance_to(Vector3(0, 0, 17)) < 1.6, "a visit does not begin where the level does")
	var fight := level.get_node("Fight") as EncounterZone
	check(fight.done and level.find_children("*", "Enemy", true, false).is_empty(), "somebody is left to fight")
	fight.start()
	check(not fight.running, "a fight began on a visit")
	Game.set_objective("Go on")
	check(Game.objective == goal, "back there, the objective is not the story's but '%s'" % Game.objective)

	# Found: ammunition, a hidden place, a page and a puzzle's flag. Saved with no checkpoint.
	Game.loadout.give_weapon(&"rivet_gun")
	var rivets := int(Game.loadout.reserve.rivets)
	level.player.global_position = Vector3(2, 0.1, 14)
	await get_tree().create_timer(0.3).timeout
	level.player.global_position = Vector3(10, 0.1, 18)
	await get_tree().create_timer(0.3).timeout
	Game.set_flag(&"puzzle_of_test")
	await get_tree().create_timer(0.1).timeout
	saved("after finding something")
	var data := SaveFile.read()
	check(int(data.completed.l1_station.secrets) == 1 and data.flags.get("puzzle_of_test") == true, "what was found is not in the save")
	var carried := int(Game.loadout.reserve.rivets)
	check(carried > rivets, "the rivets were not taken")

	# As after a crash: only the file is left
	Game.looking = {}
	await Game.continue_game()
	await settle()
	home("continue after a crash")
	check(Game.flag(&"puzzle_of_test") == true, "the story does not know what was solved")
	check(int(Game.loadout.reserve.rivets) == carried, "the rivets were lost on the way back")

	level = await look(&"l1_station")
	check(level != null and level.get_node_or_null("Rivets") == null and level.secrets().x == 1, "something can be found twice")
	(level.get_node("Checkpoint") as Checkpoint).activate()
	saved("at a checkpoint of the visit")
	Game.to_title()
	await settle()
	check(Game.looking.is_empty(), "the title is still a visit")
	saved("after quitting to the title")
	await Game.continue_game()
	await settle()
	home("continue after quitting")

func _end_and_death() -> void:
	var level := await look(&"l1_station")
	(level.get_node("PowerSwitch") as Switch).use(level.player)
	var deaths := int(Game.stats.deaths)
	level.player.global_position = Vector3(0, 0.1, 6)
	await get_tree().create_timer(0.3).timeout
	check(Game.checkpoint_id == "Checkpoint", "a checkpoint used long ago does not count on a visit")
	var opened: bool = Game.flag(&"example_power")
	level.player.health = 0.0
	Game.loadout.health = 0.0
	saved("dead on a visit")
	check(float(SaveFile.read().loadout.health) > 0.0, "the story came out of it dead")
	await Game.retry()
	await settle()
	level = now_in(&"l1_station")
	check(level != null and not Game.looking.is_empty(), "a death ends the visit")
	check(int(Game.stats.deaths) == deaths + 1 and Game.loadout.health >= Game.retry_floor().health, "a death on a visit costs something")
	if level:
		check(level.player.global_position.distance_to(Vector3(0, 0, 6)) < 1.6, "a death does not lead to the visit's checkpoint")
		check(opened and (level.get_node("PowerSwitch") as Switch).is_on, "a death undid what was done")
	saved("after a death")
	var menu := PauseMenu.new()
	level.add_child(menu)
	menu._reload()
	await settle()
	level = now_in(&"l1_station")
	check(level != null and not Game.looking.is_empty(), "loading the checkpoint ends the visit")
	check(int(Game.stats.deaths) == deaths + 1, "loading the checkpoint on a visit counts as a death")
	var before := SaveFile.read()
	level.finish()
	await settle()
	home("the end of the level")
	var after := SaveFile.read()
	check(after.level_starts.keys() == before.level_starts.keys() and after.reached == before.reached, "the end of the level ran the story on")
	check(Game.leads_back(&"l1_station", ""), "a level can be looked round only once")

## What is fired, thrown or injected on a visit is spent, and a wound stays a wound.
func _used_up() -> void:
	Game.loadout.reserve.rivets = 30
	Game.loadout.injectors = 2
	Game.save()
	var level := await look(&"l1_station")
	Game.loadout.reserve.rivets = 1
	Game.loadout.injectors = 0
	level.player.health = 40.0
	Game.loadout.health = 40.0
	(level.get_node("Checkpoint") as Checkpoint).activate()
	var health := Game.loadout.health
	for from: String in ["the save", "the story"]:
		var has: Dictionary = SaveFile.read().loadout if from == "the save" else Game.loadout.to_dict()
		check(int(has.reserve.rivets) == 1 and int(has.injectors) == 0 and is_equal_approx(float(has.health), health), "%s does not have what was left after the visit: %s" % [from, has])
		if from == "the save":
			Game.back_to_story()
			await settle()
	home("after using things up")

## The rivets and the nook of the first level were found on a visit, and the third is started again: they are there to be found
## once more. A chapter begun after the find keeps it, and there they are gone.
func _found_again() -> void:
	# Through the Kettle a second time, which is as it was left
	Game.level_states.kettle["mine"] = true
	for id: StringName in [&"heights", &"kettle"]:
		Game.note_cleared(id, Vector2i(0, 1))
		Game.next_level()
		check(id != &"heights" or Game.level_states.kettle.has("mine"), "the Kettle begins afresh the second time")
		await settle()
	check(Game.level_id == &"l2_workings", "the story does not go on to the fourth level, but to %s" % Game.level_id)
	Game.replay_level(&"heights")
	await settle()
	for turn: Array in [["again", 0], ["and again", 0]]:
		var level := await look(&"l1_station")
		check(level.get_node_or_null("Rivets") != null and level.secrets().x == turn[1], "%s: what was found before the restart is lost" % turn[0])
		check(int(SaveFile.read().completed.l1_station.secrets) == 1, "%s: Chapters forgot a hidden place" % turn[0])
		level.player.global_position = Vector3(2, 0.1, 14)
		await get_tree().create_timer(0.3).timeout
		check(level.get_node_or_null("Rivets") == null, "%s: the rivets were not taken" % turn[0])
		await get_tree().create_timer(0.1).timeout
		check(Game.read_save(), "the save does not load")
		Game.replay_level(&"heights")
		await settle()
	Game.replay_level(&"l2_workings")
	await settle()
	var there := await look(&"l1_station")
	check(there.get_node_or_null("Rivets") == null and there.secrets().x == 1, "a chapter begun after the find has it twice")
	Game.back_to_story()
	await settle()
	check(Game.read_save(), "the save does not load")
	Game.replay_level(&"heights")
	await settle()
	(Game.level.get_node("Checkpoint") as Checkpoint).activate()

## Back and Continue, or another chapter, while a visit is still loading.
func _while_loading() -> void:
	Game.go_through(&"l1_station", "", "Checkpoint")
	check(Game._busy, "the visit does not load")
	Game.continue_game()
	check(not Game.read_save(), "a save can be read under a level that is loading")
	Game.new_game(Tuning.STANDARD)
	await settle()
	var level := now_in(&"l1_station")
	check(level != null and not Game.looking.is_empty(), "Continue under the loading screen made the visit the story")
	(level.get_node("Checkpoint") as Checkpoint).activate()
	saved("after Continue under the loading screen")
	Game.back_to_story()
	await settle()
	home("after Continue under the loading screen")

## A level started again is not cleared, and what was picked up in it is not picked up a second time by looking round.
func _again() -> void:
	Game.replay_level(&"kettle")
	await settle()
	check(Game.leads_back(&"l1_station", "") and not Game.leads_back(&"kettle", ""), "started the second again, and the wrong levels are open")
	Game.replay_level(&"l1_station")
	await settle()
	Game.note_cleared(&"l1_station", Vector2i(0, 1))
	Game.save()
	Game.replay_level(&"heights")
	await settle()
	check(SaveFile.read().level == "heights" and Game.leads_back(&"l1_station", ""), "the first level, played again to its end, is shut to a later chapter")

## Started again and left half-way, a level is open to the chapters after it, and stands as it was when it was cleared.
func _half_way() -> void:
	Game.level_states.l1_station["mine"] = true
	for id: StringName in [&"l1_station", &"kettle"]:
		Game.replay_level(id)
		await settle()
		check(not Game.level_states.get(String(id), {}).has("mine"), "%s does not begin afresh" % id)
		Game.save()
		check(Game.read_save(), "the save does not load")
		Game.replay_level(&"heights")
		await settle()
		for to: StringName in [&"l1_station", &"kettle"]:
			check(Game.leads_back(to, ""), "%s left half-way: the way to %s is shut" % [id, to])
		check(Game.level_states.l1_station.has("mine"), "%s left half-way: the first level is not as it was left" % id)
	var level := await look(&"l1_station")
	check(level != null, "the way back into the first level does not work")
	Game.back_to_story()
	await settle()
	check(Game.level_id == &"heights" and Game.looking.is_empty(), "no way back out of the first level")
	# A save that has not kept the cleared level: what stands there is quiet
	Game.level_starts.heights.get("rooms", {}).erase("l1_station")
	Game.behind.erase("l1_station")
	Game.replay_level(&"heights")
	await settle()
	level = await look(&"l1_station")
	check(level != null and level.peace, "a level of which only half is kept is not at peace")
	Game.back_to_story()
	await settle()

func _old_save() -> void:
	var data := Game.snapshot()
	data.erase("behind")
	data.level = "heights"
	data.step = 2
	data.chapter = "heights"
	data.turn = 0
	data.completed = {l1_station = {secrets = 0, of = 1}, kettle = {secrets = 0, of = 0}, l3_cisterns = {secrets = 1, of = 3}}
	for start: Dictionary in data.level_starts.values():
		start.erase("behind")
	SaveFile.write(data)
	var read := SaveFile.read()
	check(read.level_starts.heights.behind.has("kettle") and not read.level_starts.heights.behind.has("heights"), "an old save's beginnings do not know what lies behind them")
	check(Game.read_save() and Game.level_id == &"heights", "an old save does not load")
	check(Game.leads_back(&"l1_station", "") and Game.leads_back(&"kettle", ""), "an old save does not open its cleared levels")
	check(not Game.leads_back(&"heights", "") and not Game.leads_back(&"l3_cisterns", ""), "an old save opens levels further on")
