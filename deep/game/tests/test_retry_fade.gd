extends Node
# Going back to a checkpoint freezes the old level while the screen fades, and menus stay shut meanwhile.

var bad: Array[String] = []
var arena: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open_arena() -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)

func close_arena() -> void:
	Game.reached = []
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await ticks(2)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_retry_fade.json"
	SaveFile.erase()
	Game.level_paths = {&"l1_station": "res://tests/example_level.tscn"}
	Game.new_game(Tuning.STANDARD)
	while Game._busy:
		await get_tree().process_frame
	await ticks(3)
	(Game.level as Level).level_id = &"l1_station"
	Game.level_id = &"l1_station"
	Game.save()
	var level := Game.level as Level
	level.hud.open_screen("res://ui/pause_menu.gd")
	await get_tree().process_frame
	(level.hud._open as PauseMenu)._reload()
	await get_tree().process_frame
	await get_tree().process_frame
	check(Game._busy, "the reload did not begin")
	level.player.take_hit(Hit.make(40, &"acid", null, Vector3.ZERO, Vector3.UP))
	check(get_tree().paused, "the old level plays on under the fade, and its damage lands on the restored game")
	while Game._busy:
		await get_tree().process_frame
	check(not get_tree().paused and Game.level != null and Game.level != level, "the level did not come back")
	# Start pressed at any moment while the next chapter comes in must not leave it paused.
	level = Game.level as Level
	Game.start_level(&"l1_station")
	while Game._busy:
		if is_instance_valid(Game.level) and Game.level is Level:
			check((Game.level as Level).hud.open_screen("res://ui/pause_menu.gd") == null, "a menu opened while the chapter changes")
		await get_tree().process_frame
	check(not get_tree().paused and Game.level != level, "the new chapter starts paused")
	# One flick of the stick, reported many times, moves a setting one step.
	var was: Variant = Settings.values[&"fov"]
	Settings.values[&"fov"] = 0
	var row := SettingRow.new(&"fov", "")
	add_child(row)
	var nudged := []
	row.options = ["a", "b", "c", "d"]
	row.option_values = [0, 1, 2, 3]
	row.picked.connect(func(v: Variant) -> void: nudged.append(v))
	for x: float in [0.3, 0.6, 0.8, 1.0, 0.9, 0.1]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = x
		row._gui_input(stick)
	check(nudged.size() == 1, "one flick of the stick changed a setting %d times" % nudged.size())
	row.queue_free()
	Settings.put(&"fov", was)
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.reached = []
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	return bad
