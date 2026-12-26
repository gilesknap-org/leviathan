extends Node
# See press.gd.

const HANDS := preload("res://levels/l5_engine/test/hands.gd")
const BALCONY := Vector3(0, 24.1, 47.2)

var player: Player
## roof: for places only the hook leads to (the first pump); ladder.gd proves the hook
var roof := false

func play(args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://press_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	Game.set_flag(&"l5_seen")
	Game.set_flag(&"l5_control")
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 40:
		await get_tree().physics_frame
	var level := Game.level as Level
	# Everything is asked for from one start, the shaft and the island too: see EngineWays
	(level.get_node(^"Navigation") as NavigationRegion3D).navigation_mesh = level.get(&"_whole")
	player = level.player
	player.invulnerable = true
	for n: Node in level.find_children("*", "EncounterZone", true, false) + get_tree().get_nodes_in_group(&"enemy"):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	# The map of ways takes its time on a busy machine
	while NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, BALCONY).distance_to(BALCONY) > 2.0:
		await get_tree().physics_frame
	# x,y,z ... : how open is it there? Places to stand within a step, out of 96
	roof = "spots" in args
	var spots := Array(args).filter(func(a: String) -> bool: return a.count(",") == 2)
	if spots:
		for a: String in spots:
			var v := a.split_floats(",")
			var there := Vector3(v[0], v[1], v[2])
			print("SPOT %s: %d standing places, %.1f m from the map of ways" % [a, _places(there + Vector3.UP * 0.3, 3.0).size(), NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, there).distance_to(there)])
		return
	# after: as it is once the bore is out
	if "after" in args:
		args = PackedStringArray(["TheCollar"])
		level.bore.gone()
		level.call(&"_hide", ["Trunk", "Shell"])
		level.heart.bare_wound(true)
		(level.rhythm as EngineRhythm).begin()
	if "roof" in args:
		roof = true
		args = PackedStringArray(["PumpPlate"])
	var things := get_tree().get_nodes_in_group(&"interactable")
	# What moves the story on comes last
	things.sort_custom(func(a: Node, b: Node) -> bool: return _late(a) < _late(b))
	var bad := 0
	for thing: Node3D in things:
		if not is_instance_valid(thing) or args and not str(level.get_path_to(thing)).contains(args[0]):
			continue
		bad += int(not await _try(level, thing))
	print("PRESS %d things, %d cannot be worked" % [things.size(), bad])
	var map := player.get_world_3d().navigation_map
	for p: Pickup in level.find_children("*", "Pickup", true, false):
		var near := NavigationServer3D.map_get_closest_point(map, p.global_position)
		if near.distance_to(p.global_position) > 1.0:
			print("SUPPLY %s %s at %s: %.1f m from any way on foot" % [p.name, p.kind, p.global_position.snapped(Vector3.ONE * 0.1), near.distance_to(p.global_position)])

func _late(n: Node) -> int:
	return 4 if n.name == &"RopeUse" else 3 if n is EnginePull else 2 if n is EngineFeed else 1 if not n is Interactable or not (n as Interactable).once else 0

func _try(level: Level, thing: Node3D) -> bool:
	var id := str(level.get_path_to(thing))
	# Later things are asleep until their time
	while Story.in_cutscene:
		await get_tree().physics_frame
	if thing.get("enabled") == false:
		thing.set("enabled", true)
	var used := [false]
	if thing is Interactable:
		(thing as Interactable).used.connect(func(_p: Player) -> void: used[0] = true)
	var door := thing.get_parent() as Door
	if door:
		door.close()
	var said_ := ""
	var places := _places(thing.call(&"use_point"), 2.6 + float(thing.get("extra_reach") if thing.get("extra_reach") else 0.0))
	var tried := 0
	var said := ""
	# The best of them spread round it
	for n in mini(8, places.size()):
		var at: Vector3 = places[n * places.size() / mini(8, places.size())]
		tried += 1
		player.velocity = Vector3.ZERO
		player.global_position = at + Vector3.UP * 0.05
		player.reset_physics_interpolation()
		var began := 0.0
		for i in 60 * 6:
			await get_tree().physics_frame
			if not is_instance_valid(thing):
				break
			_face(thing.call(&"use_point"))
			if Story.in_cutscene or get_tree().paused:
				if is_instance_valid(level.hud._open):
					level.hud._open.queue_free()
			if i > 12:
				Input.action_press(&"interact")
			# The bore keeps its own progress: that it moves is enough
			if thing is EnginePull:
				began = maxf(began, (thing as EnginePull).done)
				used[0] = began > 0.02
			if door:
				used[0] = used[0] or i > 12 and door.is_open
			if i == 50 and player.interact.target != thing:
				var eye := player.view.aim_origin()
				var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, thing.call(&"use_point"), Layers.WORLD))
				said_ = "; from %s it is %.2f m off, the prompt is for %s, in between %s, scene %s" % [at.snapped(Vector3.ONE * 0.1), eye.distance_to(thing.call(&"use_point")), player.interact.target, "%s, %.2f m short" % [hit.collider.name, hit.position.distance_to(thing.call(&"use_point"))] if hit else "nothing", Story.in_cutscene]
			if used[0] or i > 60 and player.interact.target != thing:
				break
		Input.action_release(&"interact")
		for i in 8:
			await get_tree().physics_frame
		if is_instance_valid(level.hud._open):
			level.hud._open.queue_free()
		if used[0]:
			said = "worked from %s" % at.snapped(Vector3.ONE * 0.1)
			break
	print("PRESS %-34s %s; %d standing places%s" % [id, said if used[0] else "CANNOT BE WORKED" + said_, places.size(), ", at the %d. try" % tried if tried > 1 else ""])
	return used[0]

## Where a body fits, with floor under it, on foot from the balcony (hooks and crawlways too).
func _places(point: Vector3, reach: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var space := player.get_world_3d().direct_space_state
	var map := player.get_world_3d().navigation_map
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.6
	player.global_position = BALCONY
	for far: float in [0.7, 1.0, 1.3, 1.6, 1.9, 2.2]:
		for a in 16:
			var top := point + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 16.0) * far + Vector3.UP * 0.4
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 3.2, Layers.WORLD))
			if not hit or hit.normal.y < 0.7 or (hit.position + Vector3.UP * 1.62).distance_to(point) > reach:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.collision_mask = Layers.WORLD
			q.transform.origin = hit.position + Vector3.UP * 0.95
			if space.intersect_shape(q, 1):
				continue
			var near := NavigationServer3D.map_get_closest_point(map, hit.position)
			if not roof and near.distance_to(hit.position) > 0.7:
				continue
			out.append(hit.position)
	# One walk is enough for all that stand on the same floor
	if out and not roof:
		var path := HANDS.path(player, out[0], 7)
		if path.is_empty() or path[-1].distance_to(out[0]) > 1.0:
			print("PRESS   no way on foot to %s" % out[0].snapped(Vector3.ONE * 0.1))
			out.clear()
	return out

func _face(point: Vector3) -> void:
	var to := point - player.view.aim_origin()
	player.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
