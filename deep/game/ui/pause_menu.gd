class_name PauseMenu extends Screen

var _difficulty: Button
var _played := Look.label("", 22, Look.DIM)

func _build() -> void:
	backdrop()
	var menu := column()
	menu.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	menu.offset_left = 120
	menu.offset_right = 640
	menu.offset_top = 150
	add_child(menu)
	var level := Game.level as Level
	menu.add_child(heading(Game.title(), level.title if level else "Paused"))
	if Game.looking:
		menu.add_child(Look.label("Your story continues in %s" % Game.title_of(StringName(str(Game.looking.level))), 22, Look.DIM))
	menu.add_child(space(46))
	menu.add_child(button("Resume", close))
	menu.add_child(button("Journal", func() -> void: push(JournalScreen.new())))
	if Notebook.has_map():
		menu.add_child(button("Map", func() -> void: push(Notebook.new())))
	menu.add_child(button("Settings", func() -> void: push(SettingsScreen.new())))
	# The host's game: the guest only sees what it is set to
	_difficulty = button("", func() -> void:
		var page := DifficultyScreen.new()
		page.changing = true
		push(page), not Coop.guest)
	menu.add_child(_difficulty)
	if ToolsScreen.wanted():
		menu.add_child(button("Two-player tools", func() -> void: push(ToolsScreen.new())))
	if Coop.active:
		CoopScreen.add_to_pause(self, menu)
	if Coop.host:
		menu.add_child(button("Load last checkpoint", func() -> void:
			confirm("Go back to the last checkpoint? You’ll keep everything you’ve found." if Game.looking else "Go back to the last checkpoint? Anything since then is lost.",
				"Go back", _reload)))
	menu.add_child(button("Return to title screen", func() -> void:
		confirm("Return to the title screen? You’ll keep everything you’ve found." if Game.looking else CoopScreen.exit_warning(), "Leave", _leave)))
	var side := column(26)
	side.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	side.offset_left = -560
	side.offset_right = -120
	side.offset_top = 160
	add_child(side)
	if Game.objective:
		var box := column(6)
		box.add_child(Look.label("OBJECTIVE", 15, Look.AMBER, &"SemiBold", 3))
		var l := Look.label(Game.objective, 27)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
		side.add_child(box)
	var facts := column(6)
	facts.add_child(Look.label("SO FAR", 15, Look.AMBER, &"SemiBold", 3))
	if level:
		var s := level.secrets()
		if s.y > 0:
			facts.add_child(Look.label("%d of %d hidden places here" % [s.x, s.y], 22, Look.DIM))
	facts.add_child(_played)
	side.add_child(facts)
	Game.difficulty_changed.connect(_say_difficulty)
	_say_difficulty()

func _say_difficulty() -> void:
	var now := Tuning.NAMES[Game.difficulty]
	_difficulty.text = "Difficulty: %s" % now + (" (host only)" if Coop.guest else "")
	_played.text = "%s in the dark, on %s" % [clock(Game.seconds), now]

func _reload() -> void:
	close()
	Game.retry(false)

func _leave() -> void:
	close()
	Game.to_title()
