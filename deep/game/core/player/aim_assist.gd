class_name AimAssist extends RefCounted
# Controller aim help: friction near targets, a gentle pull while either stick moves, and slight
# bullet bending. The maths is static so it can be tested; strength 0 or a mouse switches it off.

const RANGE := 32.0
const FRICTION_CONE := 7.0
const MAGNET_CONE := 9.0
const BEND_CONE := 2.6
const BEND_MAX := 1.7

var target: Node3D
var _last := Vector2.INF
var _scan := 0.0

static func active_strength() -> float:
	return Settings.num(&"aim_assist") if Controls.pad_active else 0.0

## Look-speed multiplier for an angular error in degrees. 1 far away, lowest on target.
static func friction(error: float, target_size: float, strength: float) -> float:
	var edge := FRICTION_CONE * 0.5 + target_size
	var near := 1.0 - clampf((error - target_size * 0.5) / edge, 0.0, 1.0)
	return 1.0 - 0.55 * strength * near * near * (3.0 - 2.0 * near)

## Share of the target's own angular movement to follow, 0..0.6.
static func magnetism(error: float, strength: float) -> float:
	return 0.6 * strength * clampf(1.0 - error / MAGNET_CONE, 0.0, 1.0)

## Bend `aim` towards the nearest of `points` seen from `origin`, a little, if inside the cone.
static func bend(origin: Vector3, aim: Vector3, points: Array[Vector3], strength: float) -> Vector3:
	var best := aim
	var least := BEND_CONE * (0.5 + 0.5 * strength)
	for p in points:
		var to := (p - origin).normalized()
		var off := rad_to_deg(aim.angle_to(to))
		if off < least:
			least = off
			best = to
	if best == aim or strength <= 0.0 or least < 0.01:
		return aim
	return aim.slerp(best, clampf(BEND_MAX * strength / least, 0.0, 1.0)).normalized()

## Adjust this frame's stick look (radians: yaw, pitch). Called every frame.
func assist(player: Player, look: Vector2, delta: float) -> Vector2:
	var strength := active_strength()
	if strength <= 0.0:
		target = null
		return look
	var eye := player.view.camera.global_position
	_scan -= delta
	if _scan <= 0.0 or not _usable(target):
		_scan = 0.08
		var found := _pick(player, eye)
		if found != target:
			target = found
			_last = Vector2.INF
	if not target:
		return look
	var point: Vector3 = target.aim_point()
	var to := point - eye
	var error := rad_to_deg(player.view.forward().angle_to(to.normalized()))
	var size := rad_to_deg(atan2(target.aim_radius(), to.length()))
	look *= friction(error, size, strength)
	var angles := Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	var busy := look.length() > 0.0 or player.motor.input_vector().length() > 0.2
	if _last != Vector2.INF and busy:
		var follow := Vector2(wrapf(angles.x - _last.x, -PI, PI), angles.y - _last.y)
		if follow.length() < 0.2:
			look += follow * magnetism(error, strength) * Vector2(1.0, 0.6)
	_last = angles
	return look

func _usable(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.targetable()

func _pick(player: Player, eye: Vector3) -> Node3D:
	var best: Node3D
	var least := MAGNET_CONE
	for e: Node3D in player.get_tree().get_nodes_in_group(&"enemy"):
		if not e.targetable():
			continue
		var to: Vector3 = e.aim_point() - eye
		if to.length() > RANGE:
			continue
		var off := rad_to_deg(player.view.forward().angle_to(to.normalized())) - rad_to_deg(atan2(e.aim_radius(), to.length())) * 0.5
		if off < least and _clear(player, eye, e.aim_point()):
			least = off
			best = e
	return best

static func _clear(player: Player, from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## Points worth bending a shot towards.
static func shot_points(player: Player, eye: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for e: Node3D in player.get_tree().get_nodes_in_group(&"enemy"):
		if e.targetable() and e.global_position.distance_to(eye) < RANGE and _clear(player, eye, e.aim_point()):
			out.append(e.aim_point())
	return out
