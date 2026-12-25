extends Node
# Doors only shut the player in, never out.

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
	var door := Door.new()
	door.start_open = true
	door.position = Vector3(0, 0, 4)
	arena.add_child(door)
	var fight := EncounterZone.new()
	fight.position = Vector3(0, 2, -10)
	fight.size = Vector3(20, 4, 8)
	fight.lock_doors = [door]
	var e: Enemy = load("res://enemies/host.tscn").instantiate()
	fight.add_child(e)
	arena.add_child(fight)
	await ticks(3)
	# It sees the player through the doorway, before they have gone in.
	e.alert(player.global_position)
	check(fight.running, "a resident that notices the player should start the fight")
	check(not door.sealed, "the door locked with the player outside: the fight cannot be finished")
	player.global_position = Vector3(0, 0.1, -9)
	await ticks(4)
	check(door.sealed, "the door did not lock once the player was in")
	e.take_hit(Hit.make(9999, &"blast", player, e.global_position, Vector3.UP))
	await ticks(100)
	check(fight.done and not door.sealed, "the door did not unlock")
	await close_arena()
	return bad
