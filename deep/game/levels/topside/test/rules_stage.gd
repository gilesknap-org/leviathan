extends Node
# What rules.gd checks: the objective, saving, the sea, strays, and Mr Lamb.

var _level: Level
var _bad := 0

func play() -> void:
	Settings.volatile = true
	SaveFile.path = "user://rules_topside.json"
	SaveFile.erase()
	Game.level_id = &"topside"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/topside/topside.tscn")
	await wait(0.5)
	_level = Game.level
	var player := _level.player
	player.invulnerable = true
	Story.stop()
	await wait(0.5)

	# The camp asks for the rope, whichever jobs are done
	Game.set_flag(&"puzzle_lens")
	await _stand(Vector3(100, 2, -10))
	await wait(0.6)
	_check("objective in camp", Game.objective, "Take the rope by the fire")
	Game.set_flag(&"topside_rope")
	_check("rope last but one", Game.objective, "Stop the drill on the west hill")

	# The Nellie does not take the objective
	var was := Game.objective
	Game.set_flag(&"topside_nellie")
	_check("after the Nellie", Game.objective, was)

	# A stray does not hold a fight open
	var rig: EncounterZone = _level.find_child("RigFight", true, false)
	await _stand(Vector3(-55, 31, 74))
	await wait(6.0)
	_check("rig fight on", rig.running, true)
	await _stand(Vector3(100, 2, -10))
	for i in 200:
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.get_parent() == rig:
				e.set_physics_process(false)
				e.state = Enemy.State.IDLE if "IDLE" in Enemy.State else e.state
		await wait(1.0)
		if rig.done:
			break
	_check("strays let go", rig.done, true)

	# Drawing the drill saves
	(_level.find_child("DrillStop", true, false) as Interactable).used.emit(player)
	await wait(0.3)
	_check("saved at the rig", Game.checkpoint_id, (_level.find_child("RigEdge", true, false) as Checkpoint).save_key())

	# The sea: once to the last dry place, twice to the checkpoint
	await _stand(Vector3(22, 14.5, 143.5))
	await wait(4.0)
	var ledge := player.global_position
	print("  ledge %s" % ledge)
	player.global_position = Vector3(20, -6, 158)
	await wait(2.0)
	_check("back on the ledge", player.global_position.distance_to(ledge) < 4.0, true)
	player.global_position = Vector3(20, -6, 158)
	await wait(2.0)
	_check("then at the rig", player.global_position.distance_to((_level.find_child("RigEdge", true, false) as Checkpoint).global_position) < 6.0, true)

	# Nobody mentions Biscuit until there is one. Mr Lamb then measures it at once, if it is there
	var olwen: SurvivorMark = _level.find_child("Olwen")
	var lamb: SurvivorMark = _level.find_child("Lamb")
	_check("Olwen before", _next_words(olwen), "All those dinners I've cooked on her back. Never once asked if she was hungry.")
	Game.set_flag(&"topside_biscuit")
	_check("Olwen after", _next_words(olwen), "What's that?")
	_check("Lamb alone", _next_words(lamb), "The site is alive. I've looked, and there isn't a form for it.")
	_level.get(&"biscuit").global_position = lamb.global_position + Vector3(1, 0.3, 0)
	_check("Lamb with Biscuit", _next_words(lamb), "Biscuit is forty-three centimetres. Forty-one at breakfast.")
	await _stand(lamb.person.to_global(Vector3(0, 0.1, -1.8)))
	lamb.person.talk(player)
	for i in 60:
		await wait(1.0)
		if not Chat.busy():
			break
	_check("in the register", Game.measured.has("island") and Game.measured.has("biscuit"), true)
	_check("Lamb goes back to his form", _next_words(lamb), "The site is alive. I've looked, and there isn't a form for it.")
	print("RULES %s" % ("KEPT" if _bad == 0 else "BROKEN: %d" % _bad))

func _next_words(mark: SurvivorMark) -> String:
	mark._process(0.0)
	var section := mark.person.section
	var list := People.conversations(section, &"camp")
	var heard := int(Game.flag(StringName("chat_%s_camp" % section)))
	return list[heard][0].text if heard < list.size() else "nothing"

func _check(what: String, got: Variant, want: Variant) -> void:
	if got != want:
		_bad += 1
	print("  %s %s: %s%s" % ["ok " if got == want else "BAD", what, got, "" if got == want else " (wanted %s)" % want])

func _stand(at: Vector3) -> void:
	_level.player.velocity = Vector3.ZERO
	_level.player.global_position = at
	await wait(0.4)

func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
