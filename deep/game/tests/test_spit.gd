extends Node
# Every ranged attack really lets go of something, whatever the difficulty does to its windup.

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
	for level in 3:
		Game.difficulty = level
		for spec: Array in [[&"spitter", &"_spit"], [&"foreman", &"_slag"], [&"brood", &"_spew"]]:
			var e: Enemy = arena.spawn(spec[0], Vector3(0, 0.05, 2), false)
			e.senses.target = arena.player
			e.senses.visible = true
			e.senses.last_known = arena.player.global_position
			var thrown := [0]
			var count := func(node: Node) -> void: thrown[0] += int(node is Spit)
			arena.child_entered_tree.connect(count)
			e.begin(e.get(spec[1]))
			await ticks(int(e._windup(e.get(spec[1])) * 60.0) + 8)
			check(thrown[0] > 0, "%s threw nothing on %s" % [spec[0], Tuning.NAMES[level]])
			arena.child_entered_tree.disconnect(count)
			e.queue_free()
			await ticks(1)
	await close_arena()
	return bad
