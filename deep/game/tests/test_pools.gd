extends Node
# Stepping out of one pool into another that overlaps it, with a built water mesh in the same group.

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	var sheet := MeshInstance3D.new()
	sheet.add_to_group(&"water")
	arena.add_child(sheet)
	var pools: Array[WaterVolume] = []
	for i in 2:
		var pool := WaterVolume.new()
		pool.size = Vector3(4, 1.2, 4)
		pool.position = Vector3(i * 3, 0.8, 0)
		arena.add_child(pool)
		pools.append(pool)
	var left := [0]
	pools[0].player_left.connect(func(_p: Player) -> void: left[0] += 1)
	var motor := arena.player.motor
	arena.player.place(Transform3D(Basis.IDENTITY, Vector3(1.5, 0.05, 0)))
	await ticks(6)
	motor.water = pools[0]
	arena.player.place(Transform3D(Basis.IDENTITY, Vector3(3.5, 0.05, 0)))
	await ticks(6)
	if left[0] != 1:
		bad.append("leaving a pool was told %d times" % left[0])
	if motor.water != pools[1]:
		bad.append("still in the second pool, but not wading in it")
	Game.reached = []
	arena.queue_free()
	return bad
