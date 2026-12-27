extends SceneTree
# What the big lamp and the mirror can do to the way up for two (pair_threads.gd), without anybody climbing: every step has room and
# the light can reach each curtain past the steps next to it; and light on a step takes it away.
# run.sh headless --fixed-fps 60 --script res://levels/l3_cisterns/test/light.gd -- [map=1]

const NEXT := [[2], [6, 7], [13, 14]]	# the steps before and after each curtain

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.get_node("Game").set("level_id", &"l3_cisterns")
	change_scene_to_file("res://levels/l3_cisterns/l3_cisterns.tscn")
	for i in 40:
		await physics_frame
	var script: Script = load("res://levels/l3_cisterns/pair_threads.gd")
	var play := current_scene.get_node("Play")
	if not play.has_node("PairThreads"):
		var made: Node = script.new()
		made.name = "PairThreads"
		play.add_child(made)
	var piece: Node = play.get_node("PairThreads")
	for i in 5:
		await physics_frame
	piece.set_physics_process(false)
	var map := "map=1" in OS.get_cmdline_user_args()
	var bad := 0
	for from: Vector3 in [piece.LAMP, piece.MIRROR]:
		var who := "lamp" if from == piece.LAMP else "mirror"
		for i in 3:
			var curtain: Node3D = piece._curtains[i]
			var good := 0
			var all := 0
			var rows := []
			for v in 9:
				var row := ""
				for u in 9:
					var at: Vector3 = curtain.to_global(Vector3(curtain.size.x * ((u + 0.5) / 9.0 - 0.5), curtain.size.y * (1.0 - (v + 0.5) / 9.0), 0))
					var way: Vector3 = (at - from).normalized()
					var opens: bool = curtain.catches(from, way) and piece._clear(from, curtain.struck(from, way))
					var hits := 0
					for k: int in NEXT[i]:
						hits += int(piece._falls_on(from, way, piece._steps[k].home, piece.WIDE * 0.7))
					all += 1
					good += int(opens and hits == 0)
					row += "o" if opens and hits == 0 else ("x" if opens else ".")
				rows.append(row)
			print("%s %s, curtain %d: %d of %d places open it and leave the steps beside it" % ["ok  " if good > 12 and good < all else "BAD ", who, i, good, all])
			bad += int(good <= 12)
			if map:
				for row: String in rows:
					print("       ", row)
		var dark := []
		for k: int in piece.STEPS.size():
			if not piece._falls_on(from, (piece._steps[k].home - from).normalized(), piece._steps[k].home, 0.6):
				dark.append(k)
		print("     %s cannot reach steps %s" % [who, dark])
	# Up to 3.3 m of height a jump and the arms make good, over not much more than a step's own width: no such way past a curtain
	var order := [range(0, 3), range(3, 7), range(7, 14), range(14, 17)]
	for i in 3:
		for k: int in order[i]:
			for n in range(i + 1, 4):
				for m: int in order[n]:
					var a: Vector3 = piece.STEPS[k]
					var b: Vector3 = piece.STEPS[m]
					var flat: float = Vector2(b.x - a.x, b.z - a.z).length() - 2.0 * float(piece.WIDE)
					var curtain: Node3D = piece._curtains[i]
					var parted: bool = curtain.to_local(a).z * curtain.to_local(b).z < 0.0
					if b.y - a.y < 3.3 and flat < 2.6 and not parted:
						bad += 1
						print("BAD  from step %d to %d past curtain %d: %.1f m up, %.1f m over" % [k, m, i, b.y - a.y, flat])
	var caught: float = rad_to_deg((piece.dir(piece._rest) as Vector3).angle_to(piece.MIRROR - piece.LAMP))
	bad += int(caught > 0.2 or not piece._clear(piece.LAMP, piece.MIRROR))
	print("%s at rest the lamp shines on the mirror, %.2f degrees off" % ["ok  " if caught < 0.2 and piece._clear(piece.LAMP, piece.MIRROR) else "BAD ", caught])
	piece._shine([[piece.LAMP, piece.dir(piece._rest)]], 0.1)
	var sample: bool = piece.hot >> piece.STEPS.size() & 1
	bad += int(not sample or piece.hot != 1 << piece.STEPS.size())
	print("%s and there it falls on the sample and on nothing else: %s" % ["ok  " if sample else "BAD ", String.num_int64(piece.hot, 2)])
	print("LIGHT %d bad" % bad)
	quit(int(bad > 0))
