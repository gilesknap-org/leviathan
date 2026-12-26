extends Node

const HANDS := preload("res://levels/l5_engine/test/hands.gd")
## Along the middle of the trench, from its closed end past the rib of rock to the way up in the east
const SPOTS: Array[Vector2] = [Vector2(18.4, -29.2), Vector2(19.4, -28.4), Vector2(20.8, -26.8), Vector2(22.4, -25.4), Vector2(23.8, -23.8), Vector2(24.8, -22.8),
	Vector2(25.2, -22.2), Vector2(28.4, -18.8), Vector2(29.2, -18.0), Vector2(29.6, -17.2), Vector2(31.0, -16.2), Vector2(32.0, -14.6)]
const SHELF := 1.9
## How many steps of 1/60 s jump stays down each time. A quick tap by a hand is five or more; one is what the walker used to do.
const PRESS := {"hold": 40, "tap": 5, "one step": 1, "crouch": 40, "dash": 40, "fall": 5}
var player: Player

func play(args: PackedStringArray) -> void:
	var part := -1
	for a in args:
		if a.begins_with("part="):
			part = int(a.get_slice("=", 1))
	Settings.volatile = true
	SaveFile.path = "user://trench_l5.json"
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
	var held := 0
	var asked := 0
	for n in SPOTS.size():
		if part >= 0 and n % 2 != part:
			continue
		var spot := SPOTS[n]
		asked += 1
		var line := ""
		var best := 0
		for how: String in ["walk", "hold", "tap", "one step", "crouch", "dash", "fall"]:
			var ways := 0
			for i in 16:
				await _put(spot, 5.0 if how == "fall" else 1.0)
				if await _try(i * TAU / 16.0, how):
					ways += 1
			best += ways if how in ["walk", "tap"] else 0
			line += "  %s %d" % [how, ways]
		await _put(spot, 1.0)
		var hooks := _hooks()
		await _put(spot, 1.0)
		var from := player.global_position
		var made: int = await HANDS.run(_tick, player, [Vector3(spot.x, 2.3, spot.y).move_toward(Vector3(0, 2.3, 0), 3.0)], false, false, 6.0)
		held += int(best == 0)
		print("TRENCH %s floor %.1f, of 16 out:%s;  hooks in sight %d;  the walker's hands %s, at %s" % [spot, from.y, line, hooks, "out" if made else "HELD", player.global_position.snapped(Vector3.ONE * 0.1)])
	print("TRENCH %s: %d of %d places let nobody out who walks or taps jump" % ["HELD" if held else "ok", held, asked])

func _tick() -> void:
	await get_tree().physics_frame

func _put(spot: Vector2, height: float) -> void:
	for a: StringName in [&"move_forward", &"jump", &"crouch", &"dash"]:
		Input.action_release(a)
	player.global_position = Vector3(spot.x, height, spot.y)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	for i in 60 if height > 2.0 else 25:
		await _tick()

## Two seconds in one direction. Out is standing on the shelf's height or higher, not only passing it in the air
func _try(yaw: float, how: String) -> bool:
	player.view.set_facing(yaw, 0.0)
	Input.action_press(&"move_forward")
	if how == "crouch":
		Input.action_press(&"crouch")
	var stood := 0
	var down := 0
	for i in 120:
		if how != "walk":
			if down > 0:
				down -= 1
				if down == 0:
					Input.action_release(&"jump")
			elif player.motor.on_ground and i % 10 == 9:
				Input.action_press(&"jump")
				down = PRESS[how]
		if how == "dash" and i == 4:
			Input.action_press(&"dash")
		elif how == "dash":
			Input.action_release(&"dash")
		await _tick()
		stood = stood + 1 if player.motor.on_ground and player.global_position.y > SHELF else 0
		if stood > 6:
			return true
	return false

func _hooks() -> int:
	var eye := player.view.aim_origin()
	var grapple := player.arsenal.grapple
	return get_tree().get_nodes_in_group(&"grapple_point").filter(func(n: Node3D) -> bool:
		return n.get("enabled") and n.global_position.distance_to(eye) <= player.arsenal.info(&"grapple").reach and grapple._sees(eye, n.global_position)).size()
