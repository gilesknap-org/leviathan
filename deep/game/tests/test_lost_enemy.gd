extends Node
# An enemy that falls out of the world must not hold an encounter open.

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
	arena.player.invulnerable = true
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	fight.position = Vector3(0, 0, -10)
	var e: Enemy = load("res://enemies/warden.tscn").instantiate()
	fight.add_child(e)
	arena.add_child(fight)
	fight.start()
	e.global_position = Vector3(0, -600, 0)
	await ticks(5)
	check(not e.alive if is_instance_valid(e) else true, "it falls for ever")
	check(fight.done, "the encounter never ends")
	await close_arena()
	return bad
