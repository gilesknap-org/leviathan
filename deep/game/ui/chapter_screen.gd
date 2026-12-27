class_name ChapterScreen extends Screen
# Play any level reached so far again, with what you carried into it, or look round one that is cleared.

const TITLE := 520.0
const POINTS := 30

func _build() -> void:
	var data := SaveFile.read()
	var menu := column(2)
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 1500
	menu.offset_top = 210
	add_child(menu)
	menu.add_child(heading("Chapters"))
	menu.add_child(space(40))
	var list := Game.chapters()
	var listed: Array[String] = []
	var above: Array[Button] = []
	for i in list.size():
		var id := String(list[i].id)
		# Once each, though play may pass through more than once.
		if id in listed or not Game.has_level(StringName(id)):
			continue
		listed.append(id)
		var open: bool = id in data.reached
		var name_ := "%d    %s" % [listed.size(), list[i].title if open else "—"]
		var again := _play.bind(StringName(id))
		var row := HBoxContainer.new()
		menu.add_child(row)
		var choices: Array[Button] = []
		var first: Control
		if Game.can_look(data, StringName(id)):
			first = _name_only(name_)
			choices = [button("Look around", Game.look_around.bind(StringName(id)), true, POINTS), button("Restart chapter", again, true, POINTS)]
		else:
			first = button(name_, again, open, POINTS)
			if open:
				choices = [first as Button]
		first.custom_minimum_size.x = TITLE
		row.add_child(first)
		for choice in choices:
			if choice != first:
				row.add_child(choice)
		var done: Dictionary = data.completed.get(id, {})
		if done and int(done.get("of", 0)) > 0:
			row.add_child(Look.label("    %d of %d hidden places" % [int(done.get("secrets", 0)), int(done.of)], 18, Look.DIM))
		if choices:
			_link(above, choices)
			above = choices

## The title of a level with two choices beside it, in line with the titles that are a button themselves.
func _name_only(text: String) -> Control:
	var out := button(text, Callable(), false, POINTS)
	out.add_theme_color_override(&"font_disabled_color", Look.BONE)
	out.mouse_filter = MOUSE_FILTER_IGNORE
	return out

## Up and down go to the next row, never past one that has its only choice further left.
static func _link(above: Array[Button], below: Array[Button]) -> void:
	for i in above.size():
		above[i].focus_neighbor_bottom = above[i].get_path_to(below[mini(i, below.size() - 1)])
	for i in below.size():
		if above:
			below[i].focus_neighbor_top = below[i].get_path_to(above[mini(i, above.size() - 1)])

func _play(id: StringName) -> void:
	confirm("Restart this chapter? This replaces your last checkpoint. Later chapters stay open.", "Restart chapter", func() -> void:
		if Game.read_save():
			Game.replay_level(id))
