extends Node
# Smaller faults: hitches, dying with the lance on, boss in a cutscene, the wrong lesson, held keys.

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
	# A puzzle's chair was as wide as the shade round its feet, and nobody could reach the lighthouse's first prism
	var chair := Shell.outline(load("res://world/kit/chair.res"))
	check(chair.size.x > 0.3 and maxf(chair.size.x, chair.size.z) < 0.7, "a chair is %s m to bump into" % chair.size)
	await open_arena()
	var player := arena.player
	player.invulnerable = true
	player.view._dip = -0.05
	player.view._dip_speed = -1.0
	player.view._place(0.3)
	check(absf(player.view._dip) < 0.3, "one slow frame throws the camera %.1f m" % player.view._dip)
	player.arsenal.beam.active = true
	player.arsenal.beam.tick(0.016)
	player.arsenal.relax()
	check(not player.arsenal.beam._was, "the arc lance hum plays on after death")
	var b: Enemy = arena.spawn(&"brood", Vector3(0, 3, -4), false)
	Story.in_cutscene = true
	await ticks(30)
	Story.in_cutscene = false
	check(absf(b.global_position.y - 3.0) < 0.1, "the Brood Mother drops off her perch in a cutscene")
	b.queue_free()
	var d := DeathScreen.new()
	d.hit = Hit.make(10, &"melee", null, Vector3.ZERO, Vector3.UP)
	check(d._lesson() == DeathScreen.LESSONS.hazard, "killed by machinery, told nothing useful")
	d.free()
	await close_arena()
	return bad
