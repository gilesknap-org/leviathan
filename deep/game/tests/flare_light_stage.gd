extends Node
# See flare_light.gd.

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func measure(hard: int, stand: float, seed_: int, count: int) -> void:
	seed(seed_)
	Settings.volatile = true
	SaveFile.path = "user://flare_light.json"
	Game.difficulty = hard
	Game.reached = ["x"]
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, flares = 1})
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(5)
	var me := arena.player
	me.invulnerable = true
	me.set_control(true)
	var spot := Vector3(0, 0.05, 10)
	me.place(Transform3D(Basis.IDENTITY, spot))
	me.view.pitch = -1.4
	await ticks(5)
	me.arsenal.flares.throw()
	await ticks(90)
	var flare: Flare = get_tree().get_first_node_in_group(&"flare")
	me.place(Transform3D(Basis.IDENTITY, flare.global_position * Vector3(1, 0, 1) + Vector3(stand, 0.05, 0)))
	var edge: float = flare.reach * Tuning.value(&"light_fear", &"skitter")
	var pack: Array[Skitter] = []
	for i in count:
		var s: Skitter = arena.spawn(&"skitter", flare.global_position * Vector3(1, 0, 1) + Vector3(0, 0.1, -9).rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.7), false)
		pack.append(s)
		s.alert(me.global_position)
	# Hurt, and well again at once
	me.invulnerable = false
	var hits := [0]
	for s in pack:
		s.attacking.connect(func(_a: Attack) -> void: hits[0] += 1)
	var struck := [0]
	me.hurt.connect(func(_amount: float, _angle: float, _hit: Hit) -> void: struck[0] += 1)
	for lit: bool in [true, false]:
		hits[0] = 0
		struck[0] = 0
		var at := flare.global_position
		var inside := 0
		var climbing := 0
		var deepest := INF
		var total := 0
		var longest := 0
		var runs := {}
		while flare.lit if lit else total < 60 * 12:
			await get_tree().physics_frame
			total += 1
			me.top_up(100.0)
			if is_instance_valid(flare) and flare.is_inside_tree():
				at = flare.global_position
			for s in pack:
				var gap := s.global_position.distance_to(at)
				deepest = minf(deepest, gap)
				if gap < edge - 0.3:
					inside += 1
					climbing += int(s._climbing)
					runs[s] = runs.get(s, 0) + 1
					longest = maxi(longest, runs[s])
				else:
					runs[s] = 0
		print("LIGHT hard=%d stand=%.0f seed=%d %s %.0f s: edge %.1f m, nearest %.1f m, inside %.1f s in all (longest stay %.1f s, on walls %.1f s), attacks begun %d, hits %d" % [
			hard, stand, seed_, "BURNING" if lit else "OUT    ", total / 60.0, edge, deepest, inside / 60.0, longest / 60.0, climbing / 60.0, hits[0], struck[0]])
	SaveFile.erase()
	arena.queue_free()
	Story.stop()
	await ticks(3)
