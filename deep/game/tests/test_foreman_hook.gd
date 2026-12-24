extends Node
# Tearing the last plate off the Foreman in mid-charge.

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
	var f: Foreman = arena.spawn(&"foreman", Vector3(0, 0.05, -10), false)
	f.lost = {&"plate_l": true, &"plate_r": true}
	f.senses.target = arena.player
	f._attack = f.charge
	f._attack_time = 10.0
	f._to(Enemy.State.ATTACK)
	f._tick_attack(0.016)
	check(f.is_charging(), "the test never got him to charge")
	f.hooked(Hit.make(8, &"melee", arena.player, f.hook_point(), Vector3.BACK))
	check(f.state == Enemy.State.STAGGER and not f.is_charging(), "still marked as charging while staggered: he then stands rooted, gliding")
	f.queue_free()
	await close_arena()
	return bad
