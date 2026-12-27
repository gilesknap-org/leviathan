extends Node
# A tip on the screen when a scene begins is gone in the same frame, and what was left of it is said afterwards.

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.new_game(Tuning.STANDARD)
	while Game.is_busy():
		await get_tree().process_frame
	Game.start_level(&"l1_station")
	while Game.is_busy() or Story.in_cutscene:
		await get_tree().process_frame
	var hints: Hints = (Game.level as Level).hud.hints
	hints._say(&"hint_aim", "{fire} Shoot   {aim} Aim for the glowing parts", [&"aim"])
	for i in 60:
		await get_tree().process_frame
	if hints.modulate.a < 0.5:
		bad.append("the tip did not come up")
	var left := hints._left
	Story.in_cutscene = true
	await get_tree().process_frame
	await get_tree().process_frame
	if hints.modulate.a > 0.0:
		bad.append("the tip stays over the scene")
	for i in 30:
		await get_tree().process_frame
	if absf(hints._left - left) > 0.2:
		bad.append("the tip is used up by the scene")
	Story.in_cutscene = false
	for i in 60:
		await get_tree().process_frame
	if hints.modulate.a < 0.5:
		bad.append("the tip does not come back after the scene")
	Game.level.queue_free()
	await get_tree().process_frame
	return bad
