extends Node
# Music comes back up when a recording is cut off by death or a level change.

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
	var bus := AudioServer.get_bus_index(&"Music")
	var full := AudioServer.get_bus_volume_linear(bus)
	Story.recording(StringName(Story.script_data.recordings.keys()[0]))
	await get_tree().create_timer(0.7).timeout
	check(AudioServer.get_bus_volume_linear(bus) < full * 0.8, "a recording did not duck the music")
	Story.stop()
	await get_tree().create_timer(0.7).timeout
	check(AudioServer.get_bus_volume_linear(bus) > full * 0.95, "the music stays ducked for good")
	return bad
