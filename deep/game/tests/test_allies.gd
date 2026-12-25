extends Node
# After the truce nothing the player aims with is drawn to a friendly warden.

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
	Game.set_flag(&"warden_truce")
	var ahead := -Basis(Vector3.UP, player.view.yaw).z
	var w: Enemy = arena.spawn(&"warden", player.global_position + ahead * 3.0, false)
	w.set_physics_process(false)
	await ticks(3)
	var eye := player.view.aim_origin()
	check(player.view.assist._pick(player, eye, player.view.forward(), player.arsenal.data) == null, "aim assist sticks to a friendly warden")
	check(player.arsenal.beam._nearest_in_cone(eye, player.view.forward(), 13.0) == null, "the arc lance locks on to a friendly warden")
	var behind: Enemy = arena.spawn(&"host", player.global_position + ahead * 6.0, false)
	w.set_physics_process(true)
	await ticks(6)  # until their hitboxes are where they stand
	w.set_physics_process(false)
	behind.set_physics_process(false)
	var line := (behind.global_position + Vector3.UP * 1.1 - eye).normalized()
	player.arsenal.gun._trace(eye, line, player.arsenal.data, eye, 0)
	check(behind.health < behind.max_health, "a friendly warden shields what is behind it")
	check(w.health == w.max_health, "a round hurts a friendly warden")
	behind.free()
	Game.set_flag(&"warden_truce", false)
	check(player.view.assist._pick(player, eye, player.view.forward(), player.arsenal.data) == w, "aim assist ignores a hostile warden")
	w.queue_free()
	await close_arena()
	return bad
