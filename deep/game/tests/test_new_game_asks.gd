extends Node
# A new game never replaces a saved one without a question, and the button in hand is the one that does nothing.

func run() -> Array[String]:
	var bad: Array[String] = []
	var old := SaveFile.path
	SaveFile.path = "user://test_new_game_asks.json"
	SaveFile.erase()
	var save := {level = "kettle", chapter = "kettle", step = 1, reached = ["l1_station", "kettle"], completed = {l1_station = {secrets = 5, of = 8}}, seconds = 3075.0}
	SaveFile.write(SaveFile.upgrade(save))
	var title: Screen = (load("res://ui/title.tscn") as PackedScene).instantiate()
	add_child(title)
	await _wait()
	_press(title, "New game")
	await _wait()
	var hard := title._child as DifficultyScreen
	for b: Button in hard.find_children("*", "Button", true, false):
		if b.text not in Tuning.NAMES:
			continue
		b.pressed.emit()
		await _wait()
		var ask := hard._child as ConfirmScreen
		if not ask:
			bad.append("%s: a new game begins without a question" % b.text)
			break
		if ask.question != "Start a new game? You’ll lose your saved game (The Kettle).":
			bad.append("%s: it asks '%s'" % [b.text, ask.question])
		var held := get_viewport().gui_get_focus_owner() as Button
		if not held or held.text != "No":
			bad.append("%s: the button in hand is '%s'" % [b.text, held.text if held else "none"])
		_press(ask, "No")
		await _wait()
		if Game.is_busy() or SaveFile.read().seconds != 3075.0:
			bad.append("%s: No did not leave the save alone" % b.text)
	title.queue_free()
	SaveFile.erase()
	SaveFile.path = old
	await get_tree().process_frame
	return bad

func _press(on: Node, word: String) -> void:
	for b: Button in on.find_children("*", "Button", true, false):
		if b.text == word:
			b.pressed.emit()
			return

func _wait() -> void:
	for i in 4:
		await get_tree().process_frame
