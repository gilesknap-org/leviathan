class_name StepMove
# Lets a CharacterBody3D walk up stairs. Call before move_and_slide() with this tick's horizontal
# motion; returns how far the body was lifted (0 when it was not a step). `snagged`: the last tick got nowhere.

static func climb(body: CharacterBody3D, motion: Vector3, max_step: float, snagged := false) -> float:
	motion.y = 0.0
	if motion.length_squared() < 0.000001:
		return 0.0
	var from := body.global_transform
	var contact := KinematicCollision3D.new()
	if not body.test_move(from, motion, contact):
		return 0.0
	# A walkable slope is move_and_slide's business, until a crease between two of them stops it dead.
	if not snagged and contact.get_normal().angle_to(Vector3.UP) < body.floor_max_angle:
		return 0.0
	var lift := max_step
	if body.test_move(from, Vector3.UP * max_step, contact):
		lift = contact.get_travel().y
	if lift < 0.03:
		return 0.0
	var raised := from.translated(Vector3.UP * lift)
	var ahead := motion.normalized() * maxf(motion.length(), 0.08)
	if body.test_move(raised, ahead, contact):
		return 0.0
	var over := raised.translated(ahead)
	if not body.test_move(over, Vector3.DOWN * (lift + 0.05), contact):
		return 0.0
	# On the very edge it would only slide off again: go on until it can stand, if there is room.
	for further: float in [0.12, 0.17, 0.22]:
		if contact.get_normal().angle_to(Vector3.UP) < body.floor_max_angle - 0.02:
			break
		var on := raised.translated(motion.normalized() * further)
		var under := KinematicCollision3D.new()
		if body.test_move(raised, on.origin - raised.origin) or not body.test_move(on, Vector3.DOWN * (lift + 0.05), under):
			break
		ahead = on.origin - raised.origin
		over = on
		contact = under
	var landing := over.origin.y + contact.get_travel().y
	var rise := landing - from.origin.y
	if rise < 0.015 or rise > max_step:
		return 0.0
	# A capsule resting on an edge reports a slanted normal, so ask the surface itself.
	var probe := contact.get_position() + ahead.normalized() * 0.03 + Vector3.UP * 0.1
	var ray := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * 0.25, body.collision_mask, [body.get_rid()])
	var found := body.get_world_3d().direct_space_state.intersect_ray(ray)
	if not found or (found.normal as Vector3).angle_to(Vector3.UP) > body.floor_max_angle:
		return 0.0
	body.global_position = Vector3(over.origin.x, landing, over.origin.z)
	return rise
