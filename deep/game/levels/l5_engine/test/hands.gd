extends RefCounted
# Runs through points as hands do it: forward and sprint held, a jump at every edge and at every wall, and nobody to lift the player on.

## Gives back how many of the points were reached. `tick` waits for one physics frame. `up`: some of the points are reached by being carried;
## then one stands still until up there, unless `keen`.
static func run(tick: Callable, player: Player, way: Array, up := false, keen := false, limit := 12.0) -> int:
	var next := 0
	var held := 0
	var time := 0
	Input.action_press(&"sprint")
	while next < way.size() and time < 60 * limit and player.alive:
		await tick.call()
		time += 1
		# Taken up by the breath: from here on it is the next that counts
		if up and next + 1 < way.size() and way[next + 1].y > way[next].y + 3.0 and player.global_position.y > way[next].y + 1.5:
			next += 1
		var to: Vector3 = (way[next] - player.global_position) * Vector3(1, 0, 1)
		if to.length() < (1.6 if up else 0.9) and absf(way[next].y - player.global_position.y) < (2.0 if up else 0.9):
			next += 1
			continue
		if up and not keen and way[next].y > player.global_position.y + 3.0:
			Input.action_release(&"move_forward")
			Input.action_release(&"jump")
			held = 0
			continue
		Input.action_press(&"move_forward")
		player.view.set_facing(atan2(-to.x, -to.z), 0.0)
		held = held + 1 if player.velocity.length() < 1.0 else 0
		var ahead := player.global_position + to.normalized() * 0.35 + Vector3.UP * 0.3
		var edge := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.3, Layers.WORLD)).is_empty()
		if player.motor.on_ground and (edge or held > 8):
			held = 0
			Input.action_press(&"jump")
		else:
			Input.action_release(&"jump")
	for a: StringName in [&"move_forward", &"sprint", &"jump"]:
		Input.action_release(a)
	return next
