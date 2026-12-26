extends Node

const HANDS := preload("res://levels/l5_engine/test/hands.gd")
## Along the middle of the trench, from its closed end past the rib of rock to the way up in the east
const SPOTS: Array[Vector2] = [Vector2(18.4, -29.2), Vector2(19.4, -28.4), Vector2(20.8, -26.8), Vector2(22.4, -25.4), Vector2(23.8, -23.8), Vector2(24.8, -22.8),
	Vector2(25.2, -22.2), Vector2(28.4, -18.8), Vector2(29.2, -18.0), Vector2(29.6, -17.2), Vector2(31.0, -16.2), Vector2(32.0, -14.6)]
const SHELF := 1.9
## The boards from the floor up to the ring (dress_east.py): where one gets on, the foot, along them, and a stride further on the ring.
## The first is this side of the rib of rock, for the first seven of SPOTS
const BOARDS: Array[Array] = [[Vector2(23.7, -25.0), Vector2(24.03, -24.43), Vector2(25.75, -21.38), Vector2(25.74, -20.86), Vector2(25.7, -19.9)],
	[Vector2(32.0, -15.5), Vector2(32.31, -14.98), Vector2(32.62, -12.42), Vector2(32.24, -11.15), Vector2(32.0, -10.2)]]
## Near the head of either: whoever starts from standing here, slowly or askew, must not be stopped by a lip
const STANDING: Array[Vector2] = [Vector2(25.58, -21.68), Vector2(32.58, -12.76)]
## How many steps of 1/60 s jump stays down each time. A quick tap by a hand is five or more; one is what the walker does.
const PRESS := {"hold": 40, "tap": 5, "one step": 1, "crouch": 40, "dash": 40, "fall": 5}
var player: Player

func play(args: PackedStringArray) -> void:
	var part := -1
	var picture := ""
	for a in args:
		if a.begins_with("picture="):
			picture = a.get_slice("=", 1)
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
	if picture:
		await _pictures(picture)
		return
	var asked := 0
	var short := 0
	for n in SPOTS.size():
		if part >= 0 and n % 2 != part:
			continue
		var spot := SPOTS[n]
		asked += 1
		var line := ""
		for how: String in ["walk", "hold", "tap", "one step", "crouch", "dash", "fall"]:
			var ways := 0
			for i in 16:
				await _put(spot, 5.0 if how == "fall" else 1.0)
				if await _try(i * TAU / 16.0, how):
					ways += 1
			line += "  %s %d" % ["straight walk" if how == "walk" else how, ways]
		await _put(spot, 5.0)
		var walks := await _over_boards(BOARDS[0 if n < 7 else 1])
		short += int(not walks)
		var over := "WALK over the boards %s;  " % ("out" if walks else "HELD at %s" % player.global_position.snapped(Vector3.ONE * 0.1))
		await _put(spot, 1.0)
		var hooks := _hooks()
		await _put(spot, 1.0)
		var from := player.global_position
		var made: int = await HANDS.run(_tick, player, [Vector3(spot.x, 2.3, spot.y).move_toward(Vector3(0, 2.3, 0), 3.0)], false, false, 6.0)
		print("TRENCH %s floor %.1f, of 16 out:%s;  %shooks in sight %d;  the walker's hands %s, at %s" % [spot, from.y, line, over, hooks, "out" if made else "HELD", player.global_position.snapped(Vector3.ONE * 0.1)])
	var stopped := 0
	var starts := 0
	for n in STANDING.size():
		if part >= 0 and n != part:
			continue
		var along: Vector2 = (BOARDS[n][2] - BOARDS[n][1]).normalized()
		for aside: float in [-0.25, 0.0, 0.25]:
			for stick: float in [1.0, 0.5]:
				await _put(STANDING[n] + along.orthogonal() * aside, 1.0)
				starts += 1
				if not await _over_boards(BOARDS[n], stick):
					stopped += 1
					print("TRENCH stopped from standing at %s, %.2f aside, stick %.1f: at %s" % [STANDING[n], aside, stick, player.global_position.snapped(Vector3.ONE * 0.01)])
	print("TRENCH from standing near the head of the boards: %d of %d get on to the ring" % [starts - stopped, starts])
	print("TRENCH %s: walking alone, without a jump, gets out from %d of %d places" % ["HELD" if short or stopped else "ok", asked - short, asked])

func _tick() -> void:
	await get_tree().physics_frame

func _put(spot: Vector2, height: float) -> void:
	for a: StringName in [&"move_forward", &"jump", &"crouch", &"dash"]:
		Input.action_release(a)
	var down := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(spot.x, 3.4, spot.y), Vector3(spot.x, -2.0, spot.y), Layers.WORLD))
	var floor_at: float = down.position.y if down else 0.0
	player.global_position = Vector3(spot.x, height if height > 2.0 else floor_at + 0.6, spot.y)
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

## Round to the foot of the boards and up them, with nothing but the stick: no jump, no sprint. Who falls on to them only goes on up
func _over_boards(way: Array, stick := 1.0) -> bool:
	var start := Vector2(player.global_position.x, player.global_position.z)
	var next := 2 if player.global_position.y > 0.9 and start.distance_to(way[2]) < 3.0 else 0
	Input.action_press(&"move_forward", stick)
	for i in 60 * 9:
		var here := Vector2(player.global_position.x, player.global_position.z)
		if here.distance_to(way[next]) < 0.35:
			next += 1
			if next == way.size():
				return player.motor.on_ground and player.global_position.y > SHELF
		player.view.set_facing(atan2(here.x - way[next].x, here.y - way[next].y), 0.0)
		await _tick()
	return false

## What someone sees who has just fallen in, and from the closed end; needs run.sh render
func _pictures(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	for eye: Array in [[Vector2(23.0, -24.9), 0], [Vector2(18.4, -29.2), 0], [Vector2(20.8, -26.8), 0], [Vector2(29.6, -17.2), 1]]:
		var spot: Vector2 = eye[0]
		var middle: Vector2 = (BOARDS[eye[1]][1] + BOARDS[eye[1]][2]) * 0.5
		await _put(spot, 1.0)
		player.view.set_facing(atan2(spot.x - middle.x, spot.y - middle.y), deg_to_rad(-4.0))
		for i in 60:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/trench_%d.png" % [folder, int(spot.x)])
		print("PICTURE from %s" % spot)
