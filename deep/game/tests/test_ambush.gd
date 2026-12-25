extends Node
# Things hurt by a barrel or a press (no attacker) wake up and count as a fight.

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
	var e: Enemy = arena.spawn(&"host", Vector3(0, 0.05, 10), false)
	e.dormant = true
	e.model.freeze(true)
	var blast := Hit.make(45, &"blast", null, e.global_position, Vector3.FORWARD, 8.0)
	blast.stagger = 60.0
	e.take_hit(blast)
	await ticks(90)
	check(e.alive, "the blast was meant to be survivable")
	check(not e.dormant and not e.model._frozen, "a blast leaves a dormant host asleep while it moves about")
	check(not e.is_hunting() or Game.in_combat(), "hunting without counting as a fight")
	e.queue_free()
	await close_arena()
	return bad
