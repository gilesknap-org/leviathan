extends Node

var _out := ""
var _pad := false

func _save(title: String) -> void:
	Controls.pad_active = _pad
	Settings.device_changed.emit()
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s.png" % [title, "pad" if _pad else "keys"]))

func _mark(leaf: JournalScreen, title: String) -> void:
	for b: Button in leaf._list.find_children("*", "Button", true, false):
		if b.text == title:
			b.grab_focus()

func shoot(opt: Dictionary) -> void:
	_out = opt.out
	_pad = opt.has("pad")
	DirAccess.make_dir_recursive_absolute(_out)
	Settings.volatile = true
	SaveFile.path = "user://hints_shot.json"
	Game.loadout.give_weapon(&"spanner")
	Game.loadout.give_weapon(&"rivet_gun")
	Game.reached = ["x"]
	var level: Level = load(Game.level_path(&"l1_station")).instantiate()
	level.intro_cutscene = &""
	add_child(level)
	await get_tree().create_timer(2.5).timeout
	level.player.set_control(true)
	CoopTools.equip(level, true)
	var hud: Hud = level.hud
	hud.hints._begin(HowTo.text("sprint"), [&"sprint"], 15.0)
	Story._say(&"d1_line", Story.find_line(&"d1_line"))
	await get_tree().create_timer(0.8).timeout
	await _save("clue")
	hud.hints._left = 0.0
	Story.hush()
	var coach := CoopCoach.new()
	hud._root.add_child(coach)
	coach.setup(level)
	CoopCoach.told = {}
	coach._now = "hang"
	coach._left = 15.0
	coach._show()
	await get_tree().create_timer(2.2).timeout
	# The two must stand clear of each other
	Story._say(&"d1_line", Story.find_line(&"d1_line"))
	await get_tree().create_timer(0.8).timeout
	await _save("coach")
	for id: String in ["brace", "reel"]:
		coach._now = id
		coach._left = 15.0
		await _save(id)
	Story.hush()
	for id: String in ["d1_hub", "d1_tunnel_two", "pz_boiler_hint_1", "pz_boiler_hint_2", "d1_valves_two"]:
		Clues.hear(id)
	Game.journal = [{id = "page", title = "Radio log", text = "Nobody has called since Tuesday."}, {id = "iri_01", title = "Recording", text = "Words."}]
	hud.open_screen("res://ui/notebook.gd", {page = Notebook.JOURNAL})
	await get_tree().create_timer(0.4).timeout
	var leaf: JournalScreen = (hud._open as Notebook)._leaf
	_mark(leaf, "The Line")
	await _save("line")
	_mark(leaf, "Fighting")
	await _save("fighting")
	_mark(leaf, "The steam pipes")
	await _save("clues")
	leaf.turn(JournalScreen.STORY)
	await get_tree().create_timer(0.2).timeout
	await _save("story")
	hud._open.queue_free()
	await get_tree().create_timer(0.2).timeout
	hud.open_screen("res://coop/puzzles/tools_screen.gd")
	await get_tree().create_timer(0.4).timeout
	await _save("tools")
