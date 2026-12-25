extends Node
# Walks in at the lamp room's door, solves the lens, walks out, and says whether the island turned.

var level: Level
var player: Player
var out := ""
var _bad := 0
var _shots := 0

func _ready() -> void:
	_run()

func _run() -> void:
	await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	Settings.volatile = true
	SaveFile.path = "user://lamp_topside.json"
	SaveFile.erase()
	Game.level_id = &"topside"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/topside/topside.tscn")
	await wait(0.6)
	level = Game.level
	player = level.player
	player.invulnerable = true
	Story.stop()
	await wait(0.4)
	var sun: Node3D = get_tree().get_first_node_in_group(&"sun")
	var from := -sun.global_basis.z
	var puzzle: QuietPuzzle = get_tree().get_nodes_in_group(&"quiet_puzzle").filter(func(q: QuietPuzzle) -> bool: return q.puzzle_id == &"lens")[0]
	for room: PuzzleRoom in level.find_children("*", "PuzzleRoom", true, false):
		_doorway(room)
	for v: Array in [["road", Vector3(74, 0, -58), Vector3(60, 38, -96)], ["foot", Vector3(66, 0, -80), Vector3(60, 40, -94)], ["ring_in", Vector3(17, 0, -123), Vector3(3, 31.5, -123)], ["ring_far", Vector3(12, 0, -105), Vector3(3, 31.5, -123)]]:
		await stand(Vector3(v[1].x, level._floor(v[1].x, v[1].z) + 0.1, v[1].z))
		face(v[2])
		await shot(v[0])
	await stand(Vector3(62.2, 41.7, -88.8))
	face(Vector3(60, 43, -92))
	await shot("landing")
	await walk(Vector3(60, 41.6, -90.3))
	await walk(Vector3(60, 41.6, -95.0))
	check("walked in at the door", puzzle.occupied(), true)
	face(Vector3(60.4, 44.4, -99))
	await shot("room")
	puzzle.solve()
	while not puzzle.is_solved:
		await wait(0.25)
	await wait(6.0)
	await shot("solved")
	check("asks you out", Game.objective, "Look outside")
	check("the island waits to be seen", level.light.turned, 0.0)
	await walk(Vector3(60, 41.6, -90.3))
	await walk(Vector3(62.2, 41.6, -90.3))
	check("walked out again", puzzle.occupied(), false)
	face(Vector3(90, 25, 10))
	for i in 4:
		await wait(5.5 if i else 2.5)
		await shot("turn_%d" % i)
	await wait(8.0)
	check("turned", level.light.turned, 1.0)
	print("  the sun moved %.0f degrees; objective: %s" % [rad_to_deg(from.angle_to(-sun.global_basis.z)), Game.objective])
	print("LAMP %s" % ("GOOD" if _bad == 0 else "BAD: %d" % _bad))
	get_tree().quit()

## Level 1's test: the player's body through the door along five lines, and no trench or sill on the way.
func _doorway(room: PuzzleRoom) -> void:
	var space := room.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.75
	for x: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
		var push := PhysicsShapeQueryParameters3D.new()
		push.shape = body
		push.transform = Transform3D(Basis.IDENTITY, room.to_global(Vector3(x, 1.0, 1.0)))
		push.motion = room.global_basis * Vector3(0, 0, -3.0)
		push.collision_mask = Layers.WORLD
		check("%s door at %+.2f clear" % [room.id, x], space.cast_motion(push)[0] >= 0.99, true)
	var profile := []
	for i in 34:
		var at := room.to_global(Vector3(0, 0.6, 2.0 - i * 0.1))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.6, Layers.WORLD))
		profile.append(snappedf(hit.position.y - room.global_position.y if hit else -1.0, 0.01))
	var jump := 0.0
	for i in profile.size() - 1:
		jump = maxf(jump, absf(profile[i + 1] - profile[i]))
	print("  %s floor from 2 m outside: %s" % [room.id, profile])
	check("%s threshold steps under 0.12" % room.id, jump < 0.12, true)

func check(what: String, got: Variant, want: Variant) -> void:
	_bad += int(got != want)
	print("  %s %s: %s" % ["ok " if got == want else "BAD", what, got])

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

func stand(at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at
	await wait(0.4)

func face(at: Vector3) -> void:
	var to := at - player.view.aim_origin()
	player.view.yaw = atan2(-to.x, -to.z)
	player.view.pitch = atan2(to.y, Vector2(to.x, to.z).length())

## On foot, with the stick held forward.
func walk(to: Vector3) -> void:
	for i in 240:
		var off := to - player.global_position
		off.y = 0.0
		if off.length() < 0.3:
			break
		face(to + Vector3.UP * 1.7)
		Input.action_press(&"move_forward")
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	await wait(0.2)
	print("  walked to %s for %s" % [player.global_position.snapped(Vector3.ONE * 0.1), to])

func shot(title: String) -> void:
	if not out:
		return
	await wait(0.3)
	await RenderingServer.frame_post_draw
	var picture := get_window().get_texture().get_image()
	picture.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	picture.save_jpg("%s/lamp_%d_%s.jpg" % [out, _shots, title], 0.88)
	_shots += 1
