extends SceneTree
# Feels the floor across a puzzle room's threshold: run.sh headless --script res://levels/garden/test/sill.gd -- [level] [node]
# Heights are above the room's floor; + z is outside the door. A step of more than 6 cm between two neighbours, 5 cm apart, is told.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0] if args else "garden"
	root.get_node("Settings").volatile = true
	var level: Node = (load("res://levels/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
	if "viewing" in level:
		level.set("viewing", true)
	root.add_child(level)
	for i in 6:
		await physics_frame
	var space := root.world_3d.direct_space_state
	for room: Node3D in level.find_children(args[1] if args.size() > 1 else "Puzzle_*", "PuzzleRoom", true, false):
		var bad := 0
		for x: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
			var line := ""
			var last := INF
			for i in 101:
				var z := 3.5 - i * 0.05
				var from := room.to_global(Vector3(x, 1.6, z))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 5.0, 1))
				var y: float = room.to_local(hit.position).y if hit else -9.0
				if i % 4 == 0:
					line += "%5.2f" % y
				if last != INF and absf(y - last) > 0.06:
					bad += 1
					print("STEP  %s x %5.2f z %5.2f: %5.2f -> %5.2f" % [room.name, x, z, last, y])
				last = y
			print("FLOOR %s x %5.2f, z 3.5 to -1.5: %s" % [room.name, x, line])
		print("SILL  %s: %d steps" % [room.name, bad])
	quit()
