extends Node
# Stepping over the edge of a zone, or a pool, and back again.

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
	await open_arena()
	var player := arena.player
	player.invulnerable = true
	var zones: Array[Zone] = []
	for i in 2:
		var z := Zone.new()
		z.name = "Z%d" % i
		z.position = Vector3(-6 + i * 5.5, 1, 14)
		z.size = Vector3(6, 4, 6)
		arena.add_child(z)
		zones.append(z)
	player.global_position = Vector3(-5, 0.1, 13)
	await ticks(5)
	check(arena.zone == zones[0], "not in the first zone")
	player.global_position = Vector3(-3.2, 0.1, 13)
	await ticks(5)
	check(arena.zone == zones[1], "not in the second zone")
	player.global_position = Vector3(-5, 0.1, 13)
	await ticks(5)
	check(arena.zone == zones[0], "back in the first zone, but fog, ambience and music stay those of the second")
	var pools: Array[WaterVolume] = []
	for i in 2:
		var w := WaterVolume.new()
		w.position = Vector3(-6 + i * 5.5, 0.6, 14)
		w.size = Vector3(6, 1, 6)
		arena.add_child(w)
		pools.append(w)
	await ticks(5)
	player.global_position = Vector3(-3.2, 0.1, 13)
	await ticks(5)
	player.global_position = Vector3(-5, 0.1, 13)
	await ticks(5)
	check(player.motor.water == pools[0], "standing in water that no longer slows or splashes")
	await close_arena()
	return bad
