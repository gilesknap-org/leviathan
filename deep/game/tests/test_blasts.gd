extends Node
# A blast finds whoever is in it, however many pieces of the world lie about: it looked at the first 48 things only.

const PIECES := 200

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	var at: Vector3 = arena.player.global_position
	var floor_ := StaticBody3D.new()
	floor_.collision_layer = Layers.WORLD
	for i in PIECES:
		var piece := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.2, 0.04, 0.2)
		piece.shape = box
		piece.position = at + Vector3(i % 20 - 9.5, -0.3, i / 20 - 4.5) * 0.24
		floor_.add_child(piece)
	arena.add_child(floor_)
	var host: Enemy = load("res://enemies/host.tscn").instantiate()
	host.position = at + Vector3(1.4, 0, 0)
	arena.add_child(host)
	var barrel := ExplosiveBarrel.new()
	barrel.position = at + Vector3(-1.4, 0.03, 0)
	arena.add_child(barrel)
	var crate := Breakable.new()
	crate.position = at + Vector3(0, 0.4, -1.6)
	arena.add_child(crate)
	for i in 4:
		await get_tree().physics_frame
	host.set_physics_process(false)
	var had := {player = arena.player.health, host = host.health, barrel = barrel._health, crate = crate.health}
	Fx.explosion(at + Vector3(0, 0.3, 1.0), 4.0, 12.0)
	var has := {player = arena.player.health, host = host.health, barrel = barrel._health, crate = crate.health}
	for who: String in had:
		if has[who] >= had[who]:
			bad.append("a blast among %d pieces of floor does the %s no harm" % [PIECES, who])
	Game.reached = []
	arena.queue_free()
	return bad
