class_name ChapterScreen extends Screen
# Play any level reached so far again, with what you carried into it.

func _build() -> void:
	var data := SaveFile.read()
	var menu := column(2)
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 900
	menu.offset_top = 210
	add_child(menu)
	menu.add_child(heading("Chapters"))
	menu.add_child(space(40))
	var listed: Array[String] = []
	for i in Game.LEVELS.size():
		var id := String(Game.LEVELS[i].id)
		# Once each, though play may pass through more than once.
		if id in listed or not Game.level_exists(StringName(id)):
			continue
		listed.append(id)
		var open: bool = id in data.reached
		var row := button("%d    %s" % [listed.size(), Game.LEVELS[i].title if open else "—"], _play.bind(StringName(id)), open, 30)
		row.size_flags_horizontal = SIZE_SHRINK_BEGIN
		row.custom_minimum_size.x = 520
		menu.add_child(row)
		var done: Dictionary = data.completed.get(id, {})
		if done:
			menu.add_child(Look.label("            %d of %d hidden places" % [int(done.get("secrets", 0)), int(done.get("of", 0))], 18, Look.DIM))

func _play(id: StringName) -> void:
	confirm("Going back starts again from there. Later chapters stay open, but your place in this one is lost.", "Go back", func() -> void:
		if Game.read_save():
			Game.replay_level(id))
