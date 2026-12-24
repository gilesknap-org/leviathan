extends Node
# Why the walker stops somewhere: playthrough.gd -- wedge=1 at=6.2,0.5,-32.2 to=24,0,-30

const Stage := preload("res://levels/l1_station/test/walk_stage.gd")

func play(args: PackedStringArray) -> void:
	var opt := {}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://wedge_l1.json"
	SaveFile.erase()
	Game.level_id = &"l1_station"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/l1_station/l1_station.tscn")
	for i in 60:
		await get_tree().physics_frame
	var level := Game.level as Level
	Story.stop()
	for zone in level.find_children("*", "EncounterZone", true, false):
		zone.queue_free()
	for i in 90:
		await get_tree().physics_frame
	Story.stop()
	var player := level.player
	player.set_control(true)
	var bot: Bot = Stage.Walker.new()
	bot.setup(player, &"competent", 1)
	add_child(bot)
	var spots: PackedStringArray = str(opt.at).split("/")
	var goals: PackedStringArray = str(opt.to).split("/")
	for k in spots.size():
		player.global_position = _v(spots[k])
		player.velocity = Vector3.ZERO
		bot.goal = _v(goals[k])
		print("WEDGE at %s to %s" % [spots[k], goals[k]])
		for i in 300:
			await get_tree().physics_frame
			if i % 15 == 0:
				var ways: Array = Array(bot._path).slice(0, 3).map(func(p: Vector3) -> Vector3: return p.snapped(Vector3.ONE * 0.1))
				var hits: Array = []
				for c in player.get_slide_collision_count():
					var hit := player.get_slide_collision(c)
					hits.append("%s n%s" % [hit.get_position().snapped(Vector3.ONE * 0.1), hit.get_normal().snapped(Vector3.ONE * 0.1)])
				print("WEDGE %.2f %s v %s ground %s mode %s keys %s way %s hits %s" % [i / 60.0, player.global_position.snapped(Vector3.ONE * 0.01), player.velocity.snapped(Vector3.ONE * 0.1),
					player.motor.on_ground, player.motor.mode, bot._way().snapped(Vector3.ONE * 0.1), ways, hits])

func _v(text: String) -> Vector3:
	var bits := text.split(",")
	return Vector3(float(bits[0]), float(bits[1]), float(bits[2]))
