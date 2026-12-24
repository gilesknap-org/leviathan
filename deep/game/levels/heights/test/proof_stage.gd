extends Node

func play(what: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://proof_heights.json"
	SaveFile.erase()
	seed(4)
	Game.level_id = &"heights"
	Game.set_flag(&"heights_seen_sea")
	get_tree().change_scene_to_file("res://levels/heights/heights.tscn")
	for i in 30:
		await get_tree().physics_frame
	var level: Level = Game.level
	level.player.invulnerable = true
	for w in what:
		await call("_" + w, level)

## Every hole must be playable: search aims and powers from the tee, then from wherever the best putt stopped.
func _golf(level: Level) -> void:
	var g: HeightsGolf = level.get_node("Play/Course")
	g.set_physics_process(false)
	for i in g.holes.size():
		var h: Dictionary = g.holes[i]
		var from := Vector2(h.tee[0], h.tee[1])
		var cup := Vector2(h.cup[0], h.cup[1])
		var used := 0
		var lost := 0
		var straight := ""
		while used < 8:
			used += 1
			var best := from
			var near := INF
			var got := false
			for k in 420:
				var a := atan2(-(cup - from).x, -(cup - from).y) + randf_range(-PI, PI) * (0.25 if k % 2 else 1.0)
				var end := _roll(g, i, from, a, randf())
				if end[0] == "lost":
					lost += 1
				if end[0] == "cup":
					got = true
					break
				if end[0] == "" and (end[1] as Vector2).distance_to(cup) < near:
					near = (end[1] as Vector2).distance_to(cup)
					best = end[1]
			if got:
				straight = "in"
				break
			from = best
		print("PROOF hole %d: %s in %d putts (par %d), %d balls lost" % [i + 1, straight if straight else "NOT holed", used, h.par, lost])
	g.set_physics_process(true)

func _roll(g: HeightsGolf, i: int, from: Vector2, a: float, p: float) -> Array:
	g.hole = i
	g.pos = from
	g.vel = Vector2(-sin(a), -cos(a)) * (0.5 + pow(p, 1.25) * HeightsGolf.FULL)
	var still := 0.0
	for n in 60 * 6 * 25:
		g.clock += 1.0 / 360.0
		match g.step(1.0 / 360.0):
			"cup":
				return ["cup", g.pos]
			"wet":
				return ["wet", from]
			"shaft":
				g.pos = Vector2(g._out[3], g._out[4])
				g.vel = Vector2(g._out[5], g._out[6])
		still = still + 1.0 / 360.0 if g.vel.length() < 0.05 else 0.0
		if still > 0.25:
			break
		if g.pos.distance_to(from) > 40.0:
			return ["lost", from]
	return ["", g.pos]

## One whole turn standing in a car, then out again at the bottom.
func _wheel(level: Level) -> void:
	var w: HeightsWheel = level.get_node("Play/Wheel")
	var p := level.player
	w._run_free()
	for i in 60:
		await get_tree().physics_frame
	var car: AnimatableBody3D
	while not car:
		await get_tree().physics_frame
		for c in w._cars:
			if c.position.y < -HeightsWheel.RADIUS + 0.35 and c.position.z < 0.0:
				car = c
	p.global_position = car.global_position + Vector3(0, -HeightsWheel.HANG + 0.1, 0)
	var top := -INF
	var slip := 0.0
	var ticks := 0
	while ticks < 60 * 90:
		await get_tree().physics_frame
		ticks += 1
		top = maxf(top, p.global_position.y)
		var local := car.to_local(p.global_position)
		slip = maxf(slip, Vector2(local.x, local.z).length())
		if absf(local.y + HeightsWheel.HANG) > 0.8 or slip > 1.6:
			print("PROOF wheel: FELL at %.0f s, %s, car %s" % [ticks / 60.0, p.global_position.snapped(Vector3.ONE * 0.1), local.snapped(Vector3.ONE * 0.01)])
			return
		if ticks > 60 * 60 and car.position.y < -HeightsWheel.RADIUS + 0.1:
			break
	print("PROOF wheel: rode round in %.0f s, top %.1f m, most drift %.2f m, feet now %.2f m above the ground" % [ticks / 60.0, top, slip, p.global_position.y])
