extends Screen
# The first thing anyone sees. STATION NINE until the truth is out.

var _save := {}
var _sea := ColorRect.new()

func _build() -> void:
	can_back = false
	footer = "{ui_accept} Select"
	_save = SaveFile.read()
	var known := Game.knows(_save.flags)
	_sea.set_anchors_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/shaders/title.gdshader")
	m.set_shader_parameter(&"awake", 1.0 if known else 0.0)
	m.set_shader_parameter(&"still", 1.0 if Settings.on(&"reduce_motion") else 0.0)
	_sea.material = m
	add_child(_sea)
	_backdrop = _sea
	resized.connect(func() -> void: m.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0)))
	var menu := column(2)
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 900
	menu.offset_top = 210
	add_child(menu)
	var word := Look.label("LEVIATHAN" if known else "STATION NINE", 104, Look.BONE, &"Light", 20)
	menu.add_child(word)
	var line := Look.rule(Look.AMBER, 3)
	line.custom_minimum_size.x = 84
	line.size_flags_horizontal = SIZE_SHRINK_BEGIN
	menu.add_child(line)
	menu.add_child(space(70))
	var list := column(2)
	list.size_flags_horizontal = SIZE_SHRINK_BEGIN
	list.custom_minimum_size.x = 420
	menu.add_child(list)
	var has_save: bool = _save.level != ""
	if has_save:
		var index := Game.level_index(StringName(_save.level))
		var b := button("Continue", Game.continue_game, true, 32)
		list.add_child(b)
		var where := Look.label("    %s, %s" % [Game.LEVELS[maxi(index, 0)].title, Tuning.NAMES[int(_save.difficulty)]], 18, Look.DIM)
		list.add_child(where)
		if SaveFile.condition == &"backup":
			list.add_child(_note("Your latest save could not be read. Choose Continue to load the backup."))
			list.add_child(space(4))
		list.add_child(space(6))
	elif SaveFile.condition == &"lost":
		list.add_child(_note("Your saved game could not be read. A new game will replace it."))
		list.add_child(space(14))
	list.add_child(button("New game", _new, true, 32 if not has_save else 28))
	list.add_child(button("Two players", func() -> void: push(CoopScreen.new())))
	if _save.reached.size() > 0:
		list.add_child(button("Chapters", func() -> void: push(ChapterScreen.new())))
	list.add_child(button("Settings", func() -> void: push(SettingsScreen.new())))
	list.add_child(button("Credits", func() -> void: Game.to_scene("res://ui/credits.tscn")))
	list.add_child(button("Quit", get_tree().quit))
	_stamp()
	Music.set_theme(&"title")
	Music.set_state(&"calm")
	Music.set_ambience(&"amb_storm")

func _ready() -> void:
	super()
	if Coop.active:
		# Two have come back here together. What is behind this page is about their save, and wrong once they part.
		push(CoopJoinScreen.new() if Coop.guest else CoopLobbyScreen.new()).tree_exited.connect(func() -> void:
			if is_inside_tree() and not Coop.active:
				get_tree().reload_current_scene.call_deferred())
	if Game.trouble:
		complain(Game.trouble)
		Game.trouble = ""

## Which build this is, in the corner. release.sh writes the file; there is none when run from source.
func _stamp() -> void:
	if not FileAccess.file_exists("res://build.txt"):
		return
	var l := Look.label(FileAccess.get_file_as_string("res://build.txt").strip_edges(), 15, Look.DIM)
	l.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 44)
	l.grow_horizontal = GROW_DIRECTION_BEGIN
	l.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(l)

func _note(text: String) -> Control:
	var l := Look.label(text, 20, Look.AMBER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 420
	return l

func _new() -> void:
	push(DifficultyScreen.new())
