extends Node

const HANDS := preload("res://levels/l5_engine/test/hands.gd")
const CAREFUL := preload("res://levels/l5_engine/test/careful_bot.gd")
## [where it stood, where it was going]
const PLACES: Array[Array] = [
	[Vector3(26.0, 2.5, -16.0), Vector3(16.4, 23.9, 38.6)],
	[Vector3(25.8, 2.4, -15.3), Vector3(8.6, 40, -11)],
	[Vector3(28.2, 1.1, 21.9), Vector3(34, 18, 34)],
	[Vector3(28.5, 0.3, 20.5), Vector3(43, 20, -10)],
	[Vector3(22.3, 0.0, 21.4), Vector3(16.4, 23.9, 38.6)],
	[Vector3(39.3, 20.2, -10.5), Vector3(33, 31.4, -43)],
	[Vector3(45.8, 20.1, -19.5), Vector3(33, 31.4, -43)],
	[Vector3(39.3, 6.9, -2.0), Vector3(43, 20, -10)],
	[Vector3(14.0, 4.1, -39.4), Vector3(16, 4, -47)],
	[Vector3(33.8, 18.0, 28.5), Vector3(36, 17, 14)],
	[Vector3(32.5, 18.9, 27.5), Vector3(36, 17, 14)],
	[Vector3(28.5, 18.0, 33.5), Vector3(34, 18, 34)],
	[Vector3(-0.7, 33.2, -11.5), Vector3(8.6, 40, -11)],
	[Vector3(-74.3, 6.0, -4.7), Vector3(2, 33, -12.4)],
]
## So far from where it began, with a way to the goal, counts as getting on
const ON := 8.0
var good := true
var player: Player

func play(args: PackedStringArray) -> void:
	var places := PLACES.duplicate()
	var kinds := ["hands", "walker"]
	for a in args:
		if a == "plain=1":
			kinds.append("plain")
		elif a.count(",") == 2:
			if places.size() == PLACES.size():
				places.clear()
			var v := a.split_floats(",")
			places.append([Vector3(v[0], v[1], v[2]), Vector3(0, 24, 47)])
	Settings.volatile = true
	SaveFile.path = "user://held_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	for flag: StringName in [&"revealed", &"warden_truce", &"l5_seen", &"l5_control"]:
		Game.set_flag(flag)
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 90:
		await get_tree().physics_frame
	Story.stop()
	var level := Game.level as Level
	player = level.player
	player.invulnerable = true
	player.set_control(true)
	for n: Node in level.find_children("*", "EncounterZone", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for e: Node in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	# Doors are asked by test/press.gd
	for door: Door in level.find_children("*", "Door", true, false):
		if not door.is_open and not door.locked() and not door.automatic and not door.sealed:
			door.open()
	CarefulBot.only_real_ways(level)
	for place: Array in places:
		var line := ""
		for kind: String in kinds:
			var got := 0
			var where := ""
			for n in 4:
				await _put(place[0] + [Vector3.ZERO, Vector3(0.4, 0.2, 0.3), Vector3(-0.4, 0.2, -0.3), Vector3(0, 2.5, 0)][n])
				if await _on(kind, place[1]):
					got += 1
				else:
					var way := HANDS.path(player, place[1], 5)
					where += " %s (way of %d corners, %.0f m, on by %s)" % [player.global_position.snapped(Vector3.ONE * 0.1), way.size(), _left(place[1]), Array(way.slice(0, 4)).map(func(v: Vector3) -> Vector3: return v.snapped(Vector3.ONE * 0.1))]
			line += "  %s %d of 4%s" % [kind, got, " HELD at" + where if where else ""]
			good = good and (got == 4 or kind == "plain")
		print("HELD? %s to %s:%s" % [place[0], place[1], line])
	print("HELD %s" % ("nowhere" if good else "somewhere"))

func _tick() -> void:
	await get_tree().physics_frame

func _put(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	for i in 45:
		await _tick()

func _left(goal: Vector3) -> float:
	var way := HANDS.path(player, goal, 5)
	if way.is_empty() or way[-1].distance_to(goal) > 3.0:
		return INF
	var far := player.global_position.distance_to(way[0])
	for i in range(1, way.size()):
		far += way[i].distance_to(way[i - 1])
	return far

func _on(kind: String, goal: Vector3) -> bool:
	var begun := player.global_position
	var before := Vector3.INF
	var bot: Bot = null
	if kind != "hands":
		bot = Bot.new() if kind == "plain" else CAREFUL.new()
		bot.setup(player, &"competent", 1)
		bot._query.navigation_layers = 5
		if bot is CarefulBot:
			(bot as CarefulBot).far = true
		bot.goal = goal
		add_child(bot)
	var on := false
	for go in 8:
		var here := player.global_position
		var corners: Array = []
		# A ledge the map knows no way from: off it, towards the heart. Held at a bank: another side of it. The walk does the same (_hands_on)
		if _left(goal) == INF:
			corners = [here.move_toward(Vector3(0, here.y, 0), 9.0)]
		elif here.distance_to(before) < 1.0:
			corners = [here + Vector3.FORWARD.rotated(Vector3.UP, go * PI / 4.0) * 9.0]
		elif kind == "hands":
			for p: Vector3 in HANDS.path(player, goal, 5).slice(1):
				if corners.is_empty() or p.distance_to(corners[-1]) > 0.8:
					corners.append(p)
		before = here
		if corners and kind != "plain":
			if bot:
				bot.active = false
				bot.release_all()
			await HANDS.run(_tick, player, corners.slice(0, 12), false, false, 3.0)
			if bot:
				bot.active = true
		else:
			for i in 180:
				await _tick()
		on = player.motor.on_ground and _left(goal) < INF and player.global_position.distance_to(begun) > ON or player.global_position.distance_to(goal) < 3.0
		if on:
			break
	if bot:
		bot.release_all()
		bot.queue_free()
	return on
