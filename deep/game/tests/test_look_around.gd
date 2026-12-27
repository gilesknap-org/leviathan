extends "res://tests/test_order.gd"
# Looking round a cleared level: the story place is safe whatever happens there, what is found counts once, and the level's
# end leads back.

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
	await Game.look_around(id)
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
	await _offered()
	await _visit()
	await _end_and_death()
	await _used_up()
	await _found_again()
	await _while_loading()
	await _again()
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
	var data := SaveFile.read()
	check(Game.can_look(data, &"l1_station") and Game.can_look(data, &"kettle"), "cleared levels are not open to look round")
	check(not Game.can_look(data, &"heights") and not Game.can_look(data, &"l2_workings"), "a level that is not cleared is open to look round")
	Coop.active = true
	check(not Game.can_look(data, &"l1_station"), "two players are offered to look round")
	Coop.active = false
	# The menu, by controller: from the first row down to the story's own level, and along a row
	var screen := ChapterScreen.new()
	get_tree().root.add_child(screen)
	await get_tree().create_timer(0.1).timeout
	var words := screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.disabled).map(func(b: Button) -> String: return b.text)
	check(words.count("Look around") == 2 and words.count("Restart chapter") == 2 and words.size() == 5, "Chapters offers %s" % [words])
	var at := func() -> String: return (screen.get_viewport().gui_get_focus_owner() as Button).text
	check(at.call() == "Look around", "the focus starts at %s" % at.call())
	for step_: Array in [[&"ui_right", "Restart chapter"], [&"ui_down", "Restart chapter"], [&"ui_down", "3    Halden Heights"], [&"ui_up", "Look around"], [&"ui_up", "Look around"]]:
		await _press(step_[0])
		check(at.call() == step_[1], "%s leads to %s, not %s" % [step_[0], at.call(), step_[1]])
	screen.free()

func _press(action: StringName) -> void:
	for on: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = on
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame

func _visit() -> void:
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
	check(Game.objective == "", "a visit has an objective")
	Game.visit(&"kettle")
	Game.look_around(&"kettle")
	check(Game.away.is_empty() and Game.level_id == &"l1_station" and not Game._busy, "a visit from a visit")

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
	check(int(Game.stats.deaths) == deaths and Game.loadout.health >= Game.RETRY_HEALTH, "a death on a visit costs something")
	if level:
		check(level.player.global_position.distance_to(Vector3(0, 0, 6)) < 1.6, "a death does not lead to the visit's checkpoint")
		check(opened and (level.get_node("PowerSwitch") as Switch).is_on, "a death undid what was done")
	saved("after a death")
	var before := SaveFile.read()
	level.finish()
	await settle()
	home("the end of the level")
	var after := SaveFile.read()
	check(after.level_starts.keys() == before.level_starts.keys() and after.reached == before.reached, "the end of the level ran the story on")
	check(Game.can_look(after, &"l1_station"), "a level can be looked round only once")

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
	Game.note_cleared(&"heights", Vector2i(0, 1))
	Game.next_level()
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
	Game.to_title()
	await settle()
	Game.look_around(&"l1_station")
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
	var data := SaveFile.read()
	check(Game.can_look(data, &"l1_station") and not Game.can_look(data, &"kettle"), "started the second again, and the wrong levels are open")
	Game.replay_level(&"l1_station")
	await settle()
	Game.note_cleared(&"l1_station", Vector2i(0, 1))
	Game.save()
	Game.replay_level(&"heights")
	await settle()
	data = SaveFile.read()
	check(data.level == "heights" and not Game.can_look(data, &"l1_station"), "the first level, played again, goes with what was carried out of it the first time")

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
	check(Game.can_look(read, &"l1_station") and Game.can_look(read, &"kettle"), "an old save does not open its cleared levels")
	check(not Game.can_look(read, &"heights") and not Game.can_look(read, &"l3_cisterns"), "an old save opens levels further on")
	check(read.level_starts.kettle.behind.has("l1_station") and not read.level_starts.kettle.behind.has("kettle"), "an old save's beginnings do not know what lies behind them")
	check(Game.read_save() and Game.level_id == &"heights", "an old save does not load")
