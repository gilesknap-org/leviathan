extends Node
# A checkpoint must not save a corpse.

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
	SaveFile.path = "user://test_dead_checkpoint.json"
	SaveFile.erase()
	await open_arena()
	arena.player.take_hit(Hit.make(50, &"melee", null, Vector3.ZERO, Vector3.BACK))
	arena.player.take_hit(Hit.make(80, &"melee", null, Vector3.ZERO, Vector3.BACK))
	check(not arena.player.alive, "the player did not die")
	var c := Checkpoint.new()
	c.position = arena.player.global_position
	arena.add_child(c)
	await ticks(6)
	check(not c.used and not SaveFile.exists(), "dying inside a checkpoint saved the game at the moment of death")
	SaveFile.erase()
	SaveFile.path = old
	await close_arena()
	return bad
