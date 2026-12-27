extends Node
# Loading the last checkpoint from the pause menu in the middle of a scene: the scene never happened.

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.new_game(Tuning.STANDARD)
	while Game.is_busy():
		await get_tree().process_frame
	await _settle()
	# Its opening has been seen: it would still run in place of the scene, and after this test.
	Game.openings["l1_station"] = true
	Game.start_level(&"l1_station")
	await _settle()
	var level := Game.level as Level
	Game.set_objective("Throw the main switch")
	Game.save()
	level._power()
	await get_tree().create_timer(0.5).timeout
	if not Story.in_cutscene:
		return ["no scene to leave"] as Array[String]
	level.hud.open_screen("res://ui/pause_menu.gd")
	level.hud._open._reload()
	await _settle()
	if Game.level == level:
		bad.append("the checkpoint was not loaded")
	if Game.flag(&"l1_awake"):
		bad.append("what comes after the scene is taken for done")
	if Game.objective != "Throw the main switch":
		bad.append("the objective is '%s'" % Game.objective)
	# The tests after this one have zones of their own.
	Game.level.queue_free()
	await get_tree().process_frame
	return bad

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame
	while Game.is_busy():
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
