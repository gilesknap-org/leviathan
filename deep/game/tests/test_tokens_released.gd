extends Node
# Attack tokens come back whatever interrupts the attack.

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
	for id: StringName in [&"host", &"skitter", &"stalker", &"warden", &"spitter"]:
		for how: String in ["killed", "staggered", "freed"]:
			AttackTokens.clear()
			var e: Enemy = arena.spawn(id, Vector3(0, 0.05, 13), false)
			e.senses.target = player
			e.senses.visible = true
			if id == &"spitter":
				AttackTokens.request(player, e, true)
				e.begin(e.get(&"_spit"))
			else:
				e.begin(e.attacks[0])
			check(AttackTokens.count(player, id == &"spitter") == 1, "%s took no token" % id)
			match how:
				"killed": e.take_hit(Hit.make(9999, &"blast", player, e.global_position, Vector3.UP))
				"staggered": e.stagger()
				"freed": e.free()
			check(AttackTokens.count(player, id == &"spitter") == 0, "%s %s mid-attack kept its token" % [id, how])
			if is_instance_valid(e):
				e.queue_free()
			await ticks(1)
	await close_arena()
	return bad
