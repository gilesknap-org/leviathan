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
	Game.loadout.amber = 3
	var row := Screen.first_focus(screen())
	check(row is UpgradeRow, "bench has no upgrades")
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
	level.finish()
	await wait(0.4)
	check(screen() is Summary, "no summary")
	await press(&"ui_accept")
	await settle()
	check("l2_workings" in Game.reached, "finishing did not open the next level")
	level = stand_in.call(&"l2_workings")
	Game.save()
	Game.to_title()
	await settle()
	var title := get_tree().current_scene as Screen
	check(title != null and title.scene_file_path == Game.TITLE_SCENE, "did not reach the title")
	if title:
		var first := Screen.first_focus(title) as Button
		check(first and first.text == "Continue", "title does not offer to continue")
		await press(&"ui_accept")
		await settle()
		check(Game.level != null, "continue did not load the level")
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	get_tree().paused = false
	return bad
