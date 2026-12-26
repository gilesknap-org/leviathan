extends RefCounted
# Runs through points as hands do it: forward and sprint held, a jump at every edge and at every wall, and nobody to lift the player on.

## Gives back how many of the points were reached. `tick` waits for one physics frame. `up`: some of the points are reached by being carried;
## then one stands still until up there, unless `keen`.
static func run(tick: Callable, player: Player, way: Array, up := false, keen := false, limit := 12.0) -> int:
	var next := 0
	var held := 0
	var climbing := false
	var time := 0
	Input.action_press(&"sprint")
	while next < way.size() and time < 60 * limit and player.alive:
		await tick.call()
		time += 1
		# Taken up by the breath: from here on it is the next that counts. Not by a jump onto something that stands in the way (the bore)
		var near := Vector2(player.global_position.x - way[next].x, player.global_position.z - way[next].z).length() < 4.0
		if up and next + 1 < way.size() and way[next + 1].y > way[next].y + 3.0 and player.global_position.y > way[next].y + 1.5 and (near or player.velocity.y > PlayerMotor.JUMP + 0.5):
			next += 1
		var to: Vector3 = (way[next] - player.global_position) * Vector3(1, 0, 1)
		# Squarely in front of a ladder before starting up it
		var foot: bool = not up and next + 1 < way.size() and way[next + 1].y > way[next].y + 3.0
		if to.length() < (1.6 if up else 0.25 if foot else 0.9) and absf(way[next].y - player.global_position.y) < (2.0 if up else 0.9):
			next += 1
			continue
		if up and not keen and way[next].y > player.global_position.y + 3.0:
			Input.action_release(&"move_forward")
			Input.action_release(&"jump")
			held = 0
			continue
		Input.action_press(&"move_forward")
		if foot and to.length() < 2.0:
			Input.action_release(&"sprint")
		else:
			Input.action_press(&"sprint")
		var ladder := OnLadders.beside(player, way[next - 1]) if not up and next > 0 and way[next].y > way[next - 1].y + 3.0 else null
		if ladder:
			if not OnLadders.press(player, ladder) and player.is_on_floor():
				to = (ladder.line(0.0) - player.global_position) * Vector3(1, 0, 1)
				Input.action_release(&"sprint")
				if player.interact.target == ladder or to.length() < 0.9:
					Input.action_release(&"move_forward")
			elif player.motor.mode == PlayerMotor.Mode.LADDER:
				Input.action_release(&"jump")
				held = 0
				continue
		player.view.set_facing(atan2(-to.x, -to.z), 0.0)
		held = held + 1 if player.velocity.length() < 1.0 else 0
		var ahead := player.global_position + to.normalized() * 0.35 + Vector3.UP * 0.3
		var edge := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.3, Layers.WORLD)).is_empty()
		if player.motor.on_ground and (edge or held > 8):
			climbing = held > 8
			held = 0
			Input.action_press(&"jump")
		elif not climbing or player.motor.on_ground or player.velocity.y < -3.0:
			# At a wall it stays down in the air, as everybody holds it: only so are the hands put on a ledge higher than one reaches from the ground
			climbing = false
			Input.action_release(&"jump")
	for a: StringName in [&"move_forward", &"sprint", &"jump"]:
		Input.action_release(a)
	return next

## The way on foot, however long: map_get_path gives up after 4096 pieces of floor and hands back a stump.
static func path(player: Player, to: Vector3, layers: int) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = player.get_world_3d().navigation_map
	q.start_position = player.global_position
	q.target_position = to
	q.navigation_layers = layers
	q.path_search_max_polygons = 0
	var r := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, r)
	return r.path
