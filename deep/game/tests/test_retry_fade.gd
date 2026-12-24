extends Node
# Going back to a checkpoint freezes the old level while the screen fades.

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
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.reached = []
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	return bad
