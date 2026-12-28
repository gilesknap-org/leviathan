extends Node
# New game, death, retry, finishing, the menus on the way, and continuing from the title.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func settle() -> void:
	for i in 200:
		await get_tree().process_frame
		if not Game._busy:
			break
	await wait(0.3)

func press(action: StringName) -> void:
	for on: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = on
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame

func screen() -> Screen:
	return (Game.level as Level).hud._open as Screen if Game.level else null

## A checkpoint that cannot save says so, and works once it can.
func _checkpoint(level: Level) -> void:
	var good := SaveFile.path
	var saved := [0]
	var count := func() -> void: saved[0] += 1
	Game.checkpoint_reached.connect(count)
	var point := Checkpoint.new()
	level.add_child(point)
	level.process_mode = Node.PROCESS_MODE_DISABLED
	point.activate()
	check(saved[0] == 0 and not point.used, "a level being left wrote over the save")
	level.process_mode = Node.PROCESS_MODE_INHERIT
	SaveFile.path = "user://no_such_folder/save.json"
	point.activate()
	check(saved[0] == 0 and not point.used, "a failed save was announced as progress saved")
	SaveFile.path = good
	point.activate()
	check(saved[0] == 1 and point.used, "the checkpoint did not save at the second try")
	Game.checkpoint_reached.disconnect(count)
	point.queue_free()
	Game.checkpoint_id = ""
	Game.save()
	await get_tree().process_frame

## Later finds stay in the save but out of sight until the Eye opens again.
func _replay() -> void:
	Game.set_flag(&"revealed")
	if Game.journal.is_empty():
		Game.journal.append({id = "page", title = "A page", text = "Words"})
	var held := Game.journal.size()
	Game.replay_level(&"l1_station")
	await settle()
	check(Game.title() == "LEVIATHAN" and not Game.flag(&"revealed"), "a replay forgot the name of the game")
	check(Game.journal.size() == held and Game.read_so_far().is_empty(), "a replay shows later journal entries")
	check(SaveFile.read().journal.size() == held, "a replay lost journal entries from the save")
	Game.log_opened.emit(&"page", "A page", "Words")
	check(Game.read_so_far().size() == 1, "a page found again stays hidden")
	Game.journal[0]["later"] = true
	Game.set_flag(&"revealed")
	check(Game.read_so_far().size() == held, "the Eye opened and the journal stayed shut")
	var r := Story.line("recordings", &"iri_01")
	Game.journal.append({id = "iri_01", title = r.title, text = r.text})
	var book := JournalScreen.new()
	Game.level.hud._root.add_child(book)
	book.turn(JournalScreen.STORY)
	await wait(0.1)
	check("Listen" in book.footer, "a recording cannot be listened to")
	book._listen(Game.journal[-1])
	check("Stop" in book.footer, "nothing says how to stop a recording")
	book._show(Game.journal[0])
	check(book.footer == JournalScreen.BACK, "a page offers to be listened to")
	book.queue_free()

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_flow.json"
	SaveFile.erase()
	# What lies between them is left out here; test_order.gd covers it.
	Game.level_paths = {&"l1_station": "res://tests/example_level.tscn", &"kettle": "", &"heights": "", &"l2_workings": "res://tests/example_level.tscn"}
	Game.new_game(Tuning.STANDARD)
	await settle()
	# The example scene carries its own id; stand in for the real ones.
	var stand_in := func(id: StringName) -> Level:
		var l := Game.level as Level
		if l:
			l.level_id = id
			Game.level_id = id
		return l
	var level: Level = stand_in.call(&"l1_station")
	check(level != null, "new game did not enter the first level")
	if not level:
		return bad
	check(Game.loadout.weapons.is_empty(), "new game should start unarmed")
	Game.save()
	check(SaveFile.read().level == "l1_station", "entering a level did not save")
	Game.loadout.give_weapon(&"rivet_gun")
	Game.log_opened.emit(&"page", "A page", "Words")
	await wait(0.4)
	check(screen() is Reader, "a page did not open")
	await press(&"ui_accept")
	await wait(0.2)
	check(screen() == null and not get_tree().paused, "the page did not close")
	check(Game.journal.size() == 1, "the page is not in the journal")
	await press(&"pause")
	await wait(0.1)
	check(screen() is PauseMenu and get_tree().paused, "pause did not open")
	await press(&"ui_down")
	await press(&"ui_accept")
	await wait(0.1)
	check(screen()._child is JournalScreen, "the journal did not open from the pause menu")
	await press(&"ui_cancel")
	await wait(0.1)
	await press(&"ui_cancel")
	await wait(0.1)
	check(screen() == null and not get_tree().paused, "backing out did not resume")
	await _harder()
	for page: Script in [SettingsScreen, ChapterScreen, DifficultyScreen]:
		var s: Screen = page.new()
		level.hud._root.add_child(s)
		await wait(0.05)
		check(Screen.first_focus(s) != null, "%s has nothing to select" % page.get_global_name())
		if s is SettingsScreen:
			for i in SettingsScreen.PAGES.size():
				s._show_page(i)
				await get_tree().process_frame
				check(Screen.first_focus(s) != null, "settings page %d is empty" % i)
		s.queue_free()
	level.hud.open_bench(level.player)
	await wait(0.1)
	Game.loadout.amber = 1
	var row := Screen.first_focus(screen())
	check(row is UpgradeRow, "bench has no upgrades")
	await press(&"ui_accept")
	check((screen() as BenchScreen)._hint.text == "You need 2 more red amber.", "the bench did not say what is missing")
	Game.loadout.amber = 3
	await press(&"ui_accept")
	check(Game.loadout.has_upgrade(&"rivet_gun", &"magazine") and Game.loadout.amber == 0, "the bench did not sell")
	check(level.player.arsenal.info(&"rivet_gun").magazine == 18, "the upgrade did nothing")
	screen().close()
	await wait(0.1)
	# Death and retry: back to the start of the level, which was entered unarmed.
	level.player.take_hit(Hit.make(50, &"melee", null, Vector3.ZERO, Vector3.BACK))
	level.player.take_hit(Hit.make(80, &"melee", null, Vector3.ZERO, Vector3.BACK))
	check(not level.player.alive, "the player did not die")
	await wait(1.4)
	check(screen() is DeathScreen, "no death screen")
	Game.checkpoint_id = ""
	await press(&"ui_accept")
	await settle()
	level = stand_in.call(&"l1_station")
	check(level != null and level.player.alive and level.player.health == 100.0, "retry did not restart")
	check(not Game.loadout.has_weapon(&"rivet_gun"), "retry kept things picked up since the save")
	check(int(Game.stats.deaths) == 1, "the death was not counted")
	await _checkpoint(level)
	level.finish()
	await wait(0.4)
	check(screen() is Summary, "no summary")
	check(SaveFile.read().completed.has("l1_station"), "a finished chapter was not noted in the save")
	var next: String = Game.level_paths[&"l2_workings"]
	Game.level_paths[&"l2_workings"] = "res://nowhere.tscn"
	await press(&"ui_accept")
	await wait(0.2)
	var summary := screen() as Summary
	check(summary != null and summary._leave.visible and summary._trouble.text != "", "a missing chapter was not reported on the summary")
	Game.level_paths[&"l2_workings"] = next
	if summary:
		summary._go_on()
	await settle()
	check("l2_workings" in Game.reached, "finishing did not open the next level")
	level = stand_in.call(&"l2_workings")
	Game.save()
	Game.to_title()
	await settle()
	var title := get_tree().current_scene as Screen
	check(title != null and title.scene_file_path == Game.TITLE_SCENE, "did not reach the title")
	if title:
		var chapters := title.push(ChapterScreen.new()) as ChapterScreen
		await wait(0.1)
		Game.level_paths[&"l1_station"] = "res://nowhere.tscn"
		Game.replay_level(&"l1_station")
		check(chapters._trouble.text == Game.UNAVAILABLE and (title as Screen)._trouble.text == "", "a missing chapter was not reported where it was asked for")
		Game.level_paths[&"l1_station"] = "res://tests/example_level.tscn"
		chapters.close()
		await wait(0.2)
		var first := Screen.first_focus(title) as Button
		check(first and first.text == "Continue", "title does not offer to continue")
		await press(&"ui_accept")
		await settle()
		check(Game.level != null, "continue did not load the level")
		await _replay()
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	get_tree().paused = false
	return bad

## Another difficulty from the pause menu, with the keys: at once, and in the save, of which nothing else changes.
func _harder() -> void:
	var before := SaveFile.read()
	Game.loadout.amber += 1
	await press(&"pause")
	await wait(0.1)
	var menu := screen() as PauseMenu
	check(menu._difficulty.text == "Difficulty: Standard", "the pause menu says '%s'" % menu._difficulty.text)
	for i in 8:
		if menu._difficulty.has_focus():
			break
		await press(&"ui_down")
	await press(&"ui_accept")
	await wait(0.1)
	check(menu._child is DifficultyScreen, "the difficulty cannot be chosen from the pause menu")
	await press(&"ui_down")
	await press(&"ui_accept")
	await wait(0.1)
	check(menu._child == null and menu._difficulty.has_focus(), "choosing does not lead back to the pause menu")
	check(menu._difficulty.text == "Difficulty: Nightmare", "after choosing Nightmare the pause menu says '%s'" % menu._difficulty.text)
	check(Game.difficulty == Tuning.NIGHTMARE and Tuning.value(&"injector_heal") == 45.0, "the other difficulty does not count at once")
	var after := SaveFile.read()
	check(int(after.difficulty) == Tuning.NIGHTMARE, "the other difficulty is not in the save")
	after.difficulty = before.difficulty
	check(after == before, "choosing a difficulty saved more than that")
	check(Game.choose_difficulty(Tuning.STANDARD), "the save could not be written")
	await press(&"ui_cancel")
	await wait(0.1)
	check(screen() == null, "the pause menu did not close")
	Game.loadout.amber -= 1
