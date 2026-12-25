extends SceneTree
# Pictures of places in a level: look_at.gd -- <level> <list.json> <out folder> [pattern], numbered as they are in the list
# The list holds {name, at: [x, y, z], size, eye?: [x, y, z]}; without an eye the camera finds a clear place to look from. A lamp goes with it.

func _init() -> void:
	_run.call_deferred()

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var settings := root.get_node_or_null("Settings")
	if settings:
		settings.volatile = true
	var game := root.get_node("Game")
	game.level_id = StringName(args[0])
	var level: Node = (load(game.level_path(StringName(args[0]))) as PackedScene).instantiate()
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	await process_frame
	Quality.set_tier(1, self)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 900.0
	root.add_child(cam)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 14.0
	lamp.light_energy = 1.1
	cam.add_child(lamp)
	for l in root.find_children("*", "LightFixture", true, false):
		if l.group and WorldFx.current:
			WorldFx.current.set_power(l.group, true)
	for i in 30:
		await physics_frame
	for e in root.find_children("*", "Enemy", true, false):
		e.queue_free()
	for i in 10:
		await process_frame
	var hud: Array[Node] = root.find_children("*", "CanvasLayer", true, false)
	for h: CanvasLayer in hud:
		h.hide()
	paused = true
	var space := root.get_world_3d().direct_space_state
	for k in list.size():
		if args.size() > 3 and args[3] and args[3] not in String(list[k].get("name", "")):
			continue
		var at := _v(list[k].at)
		var size: float = list[k].get("size", 0.5)
		var eye := _v(list[k].eye) if list[k].has("eye") else _place(space, at, size)
		var dir := (at - eye).normalized()
		cam.look_at_from_position(eye, at, Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP)
		cam.make_current()
		lamp.light_energy = 0.5 + eye.distance_to(at) * 0.25
		for i in 9:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [args[2], k], 0.88)
	quit()

## Whichever of a ring of places sees it best: a clear line, from a little above and to the side.
func _place(space: PhysicsDirectSpaceState3D, at: Vector3, size: float) -> Vector3:
	var best := at + Vector3(1, 0.5, 1)
	var most := -INF
	var want := clampf(size * 1.1 + 0.7, 0.9, 14.0)
	for lift: float in [0.12, 0.35, -0.2]:
		for k in 16:
			var d := Vector3(sin(TAU * k / 16.0), lift, cos(TAU * k / 16.0)).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + d * minf(size * 0.5, 0.35), at + d * want, 1))
			var room: float = at.distance_to(hit.position) - 0.15 if hit else want
			var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + d * room, at + d * minf(size * 0.5, 0.35), 1))
			var score := room / want - (0.6 if back else 0.0) - absf(lift - 0.12) * 0.4
			if score > most:
				most = score
				best = at + d * room
	return best
