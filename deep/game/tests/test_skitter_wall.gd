extends Node
# Skitters on walls: joining the fight, and losing the target as they gather to leap.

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
	var s: Skitter = arena.spawn(&"skitter", Vector3(-19, 3, 0), false)
	s.mount(Vector3(-20, 3, 0), Vector3.RIGHT)
	s.alert(arena.player.global_position)
	check(Game.in_combat(), "a skitter that arrives on a wall never counts as a fight")
	s.senses.target = arena.player
	s._attack = s._leap
	s._attack_time = s._windup(s._leap)
	s._to(Enemy.State.ATTACK)
	s.senses.target = null
	s._launch()
	check(not s._climbing, "a skitter whose target vanished mid-gather hangs on the wall for good")
	s.queue_free()
	await close_arena()
	return bad
