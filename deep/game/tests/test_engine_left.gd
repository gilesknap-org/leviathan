extends "res://tests/test_late_ways.gd"
# Out of the Engine into the Garden and in again, at every stand between the Brood Mother's death and the answer: all is as it was
# left, no scene plays twice, and the story goes on from there.

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_engine_left.json"
	SaveFile.erase()
	Game.new_game(Tuning.STANDARD)
	Game.openings["l1_station"] = true
	await settle()
	for entry: Dictionary in Game.LEVELS.slice(0, 9):
		for flag: String in Cleared.DONE[String(entry.id)]:
			Game.flags[flag] = true
		Game.note_cleared(entry.id, Vector2i.ZERO)
	for flag: String in ["l5_through", "l5_seen", "l5_control", "l5_feed_1", "l5_feed_2", "l5_feed_3", "l5_brood_dead"]:
		Game.flags[flag] = true
	Game.openings["l5_engine"] = true
	Game.start_level(&"l5_engine", 9)
	await arrived(&"l5_engine", "")

	await out_and_in("she is dead", "Go to the wound")
	check(not is_instance_valid(engine().brood) and engine().fight.done, "the Brood Mother is back")
	check(not engine().pull.enabled, "the bore can be pulled before anybody has seen it")
	await at_the_wound(true)
	check(engine().pull.enabled, "the bore cannot be pulled")

	await out_and_in("the bore seen", "Pull the bore")
	check(engine().pull.enabled, "come back to, the bore cannot be pulled")
	await at_the_wound(false)
	# As when the last catch has given way
	engine().pull.enabled = false
	engine().pull.free.emit()
	await wait(5.5)
	check(await scenes(), "the silence has no scene")
	await wait(0.5)
	silent("the bore pulled")
	check(engine().rhythm.active, "the collar does not wait")

	await out_and_in("the bore pulled", "Strike the collar three times, nine seconds apart")
	silent("come back to with the bore pulled")
	await at_the_wound(false)
	# Left for good in the Garden, and Continue
	await out()
	Game.continue_game()
	await arrived(&"l5_engine", "At_garden")
	silent("after Continue")
	check(engine().rhythm.active and not engine().pull.enabled, "after Continue the collar does not wait")
	for i in 3:
		engine().rhythm.clock = 9.0
		engine().rhythm.strike(engine().rhythm.global_position)
	await wait(9.5)
	check(engine().words.chime.enabled, "three strokes, and no chimes")

	await out_and_in("the collar struck", "Play the words on the chimes")
	silent("come back to with the collar struck")
	check(engine().words.chime.enabled and not engine().rhythm.active, "come back to, the chimes do not wait")
	engine().words.finished.emit()
	await wait(15.5)
	check(Game.flag(&"l5_answered") and engine().escape.running, "there is no answer, and no way out")
	check(not (engine().get_node("Back") as WayBack).can_use(engine().player), "the Garden is still open after the answer")
	SaveFile.erase()
	SaveFile.path = old
	Game.looking = {}
	Game.behind = {}
	Game.step = 0
	return bad

func engine() -> Level:
	return Game.level as Level

func out() -> void:
	_goal = Game.objective
	engine().player.place((engine().get_node("At_garden") as Checkpoint).spawn_transform())
	await _near(engine(), engine().get_node("Back"))
	await _use(engine(), engine().get_node("Back"))
	await arrived(&"garden", "At_l5_engine")

func out_and_in(when: String, goal: String) -> void:
	await out()
	await _walk_out(&"l5_engine")
	check(Game.objective == goal, "%s: come back to, it says '%s'" % [when, Game.objective])

## Whether a scene played. It is skipped.
func scenes() -> bool:
	var any := false
	for i in 20:
		if Story.in_cutscene:
			any = true
			Story.end_cutscene()
		await wait(0.05)
	return any

func at_the_wound(first: bool) -> void:
	var there := engine().get_node("Play/WoundWatch") as TriggerVolume
	engine().player.place(Transform3D(Basis.IDENTITY, there.global_position))
	check(await scenes() == first, "at the wound %s" % ("nothing is said" if first else "it is all said again"))

func silent(when: String) -> void:
	check(Game.flag(&"l5_pulled") and not WorldFx.current.beating, "%s: her heart beats" % when)
	check(engine().bore._body.position.y > 11.0, "%s: the bore is in her again" % when)
	check(not engine().find_children("*", "Enemy", true, false).any(func(e: Enemy) -> bool: return e.alive and e.hostile_to_player() and not e.is_queued_for_deletion()), "%s: somebody is left to fight" % when)
