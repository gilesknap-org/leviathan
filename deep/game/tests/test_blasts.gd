extends Node
# A barrel hurts whoever stands by it, however many pieces of the world lie about, and sets off the next one. Any other blast looks at the
# first 48 things only and misses them there. And a spitter bursts even if whoever killed it is gone by then.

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
	host.max_health = 1000.0
	host.health = 1000.0
	var near := func() -> Dictionary: return {player = arena.player.health, host = host.health, barrel = barrel._health, crate = crate.health}
	var had: Dictionary = near.call()
	Fx.explosion(at + Vector3(0, 0.3, 1.0), 4.0, 12.0)
	if near.call() != had:
		bad.append("another blast finds more among %d pieces of floor than it did: %s, before it %s" % [PIECES, near.call(), had])
	var first := ExplosiveBarrel.new()
	first.position = at + Vector3(0, 0.03, 1.2)
	first.damage = 60.0
	arena.add_child(first)
	var gone := {first = 0, barrel = 0, crate = 0}
	first.exploded.connect(func() -> void: gone.first += 1)
	barrel.exploded.connect(func() -> void: gone.barrel += 1)
	crate.broken.connect(func() -> void: gone.crate += 1)
	first.take_hit(Hit.make(20.0, &"blast", null, first.position, Vector3.UP))
	for i in 60:
		if gone.first:
			break
		await get_tree().physics_frame
	if arena.player.health >= had.player:
		bad.append("a barrel among %d pieces of floor does the player no harm" % PIECES)
	if host.health >= had.host:
		bad.append("a barrel among %d pieces of floor does the enemy no harm" % PIECES)
	await get_tree().create_timer(0.6).timeout
	if gone != {first = 1, barrel = 1, crate = 1}:
		bad.append("barrel, the next barrel and the crate should go once each: %s" % gone)
	bad.append_array(await _spitter(arena))
	Game.reached = []
	arena.queue_free()
	return bad

func _spitter(arena: Level) -> Array[String]:
	var spitter: Enemy = load("res://enemies/spitter.tscn").instantiate()
	spitter.position = Vector3(-10, 0.05, -12)
	arena.add_child(spitter)
	var killer: Enemy = load("res://enemies/host.tscn").instantiate()
	killer.position = Vector3(10, 0.05, -12)
	arena.add_child(killer)
	await get_tree().physics_frame
	var pools := func() -> int: return arena.find_children("*", "AcidPool", true, false).size()
	var had: int = pools.call()
	spitter._die(Hit.make(999.0, &"melee", killer, spitter.aim_point(), Vector3.FORWARD))
	killer.free()
	await get_tree().create_timer(0.8).timeout
	return [] if pools.call() > had else ["a spitter whose killer is gone does not burst"] as Array[String]
