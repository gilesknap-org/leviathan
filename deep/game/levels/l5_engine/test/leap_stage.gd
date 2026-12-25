extends Node
# See leap.gd. "out" and "keen" may stand among the points.

const HANDS := preload("res://levels/l5_engine/test/hands.gd")

func play(args: PackedStringArray) -> void:
	# "out": the breath rises and the water with it, as after her answer
	var out := "out" in args
	# "keen": holds forward all the way up as well
	var keen := "keen" in args
	var way := Array(args).filter(func(s: String) -> bool: return s.count(",") == 2).map(func(s: String) -> Vector3: return Vector3(s.get_slice(",", 0).to_float(), s.get_slice(",", 1).to_float(), s.get_slice(",", 2).to_float()))
	Settings.volatile = true
	SaveFile.path = "user://leap_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	Game.set_flag(&"l5_seen")
	if out:
		for f: StringName in [&"l5_control", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3", &"l5_brood_dead", &"l5_pulled", &"l5_answered"]:
			Game.set_flag(f)
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 40:
		await get_tree().physics_frame
	var player := (Game.level as Level).player
	player.invulnerable = true
	for n: Node in Game.level.find_children("*", "EncounterZone", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var good := 0
	var tries := 2 if out else 8
	for go in tries:
		var side := Vector3((go - 3.5) * 0.12, 0.0, (go % 3 - 1) * 0.12)
		player.velocity = Vector3.ZERO
		player.global_position = way[0] + side + Vector3.UP * 0.2
		player.reset_physics_interpolation()
		for i in 20:
			await get_tree().physics_frame
		var from := Engine.get_physics_frames()
		var next: int = 1 + await HANDS.run(func() -> void: await get_tree().physics_frame, player, way.slice(1), out, keen, 25.0 if out else 12.0)
		var time := Engine.get_physics_frames() - from
		good += int(next == way.size())
		print("LEAP %d: %s after %.1f s, at %s" % [go + 1, "there" if next == way.size() else "stopped before point %d" % next, time / 60.0, player.global_position.snapped(Vector3.ONE * 0.1)])
	print("LEAP %d of %d" % [good, tries])
