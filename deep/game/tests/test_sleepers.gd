extends Node
# What sleeps on the floor is in nobody's way, and still not safe from a blast or a machine.

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	var hosts: Array[Enemy] = []
	for i in 2:
		var host: Enemy = load("res://enemies/host.tscn").instantiate()
		host.dormant = true
		host.position = Vector3(-6 + i * 12, 0.05, -12)
		arena.add_child(host)
		hosts.append(host)
	await ticks(4)
	if arena.player.collision_mask & hosts[0].collision_layer:
		bad.append("the player trips over a sleeping host")
	Fx.explosion(hosts[0].global_position + Vector3(1.2, 0.3, 0), 4.0, 60.0, arena.player)
	var press := HazardVolume.new()
	press.damage = 20.0
	press.position = hosts[1].position
	arena.add_child(press)
	await ticks(20)
	for i in 2:
		var what: String = ["an explosion", "a machine"][i]
		if hosts[i].health >= hosts[i].max_health:
			bad.append("%s does a sleeping host no harm" % what)
		elif hosts[i].alive and hosts[i].dormant:
			bad.append("a host sleeps on through %s" % what)
	Game.reached = []
	arena.queue_free()
	return bad
