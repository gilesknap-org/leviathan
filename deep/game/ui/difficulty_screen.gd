class_name DifficultyScreen extends Screen
# Which difficulty: for a new game, or from the pause menu for the one that is running.

## For the game that is running.
var changing := false
var _hint := Look.label("", 25, Look.DIM)

func _build() -> void:
	var menu := column()
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 900
	menu.offset_top = 210
	add_child(menu)
	menu.add_child(heading("Choose difficulty", Game.title() if changing else "New game"))
	menu.add_child(space(40))
	var chosen: Button
	for i in Tuning.NAMES.size():
		var b := button(Tuning.NAMES[i], _begin.bind(i), true, 34)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.custom_minimum_size.x = 420
		b.focus_entered.connect(func() -> void: _hint.text = Tuning.BLURBS[i])
		menu.add_child(b)
		if i == (Game.difficulty if changing else Tuning.STANDARD):
			chosen = b
	menu.add_child(space(20))
	menu.add_child(_hint)
	_last_focus = chosen

func _begin(difficulty: int) -> void:
	if changing:
		if Game.choose_difficulty(difficulty):
			close()
		else:
			complain(Game.SAVE_FAILED)
		return
	var kept: String = SaveFile.read().level
	if kept:
		confirm("Start a new game? You’ll lose your saved game (%s)." % Game.title_of(StringName(kept)), "Start new game", Game.new_game.bind(difficulty))
	else:
		Game.new_game(difficulty)
