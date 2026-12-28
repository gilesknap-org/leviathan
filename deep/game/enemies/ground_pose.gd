extends SkeletonModifier3D
# Render pose only. Skeleton3D restores the animation before gameplay reads the bones.
# The ankle is not the sole. Each chain remembers the ground point in ankle space,
# preserving authored toe rolls, raised feet and the bend direction of the knee.

class Leg:
	var hip: int
	var knee: int
	var ankle: int
	var sole: Vector3
	var pin := Vector3.INF
	var normal := Vector3.UP
	var ground := Vector3.INF
	var stepping := 0.0
	var start := Vector3.ZERO
	var group: int

var model: EnemyModel
var _legs: Array[Leg] = []
var _eyes: Array[int] = []
var _head := -1
var _root := -1
var _gaze := Vector2.ZERO
var _up := Vector3.UP
var _share := 0.0
var _tick := 0
var _turn_group := 0
var _turn_time := 0.0
var _last_yaw := 0.0
var _ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.DOWN, Layers.WORLD)

func bind(to: EnemyModel) -> void:
	model = to
	var sk := model.skeleton
	_root = sk.find_bone("root")
	_head = RigHitboxes.bone_for(model, &"head")
	_last_yaw = model.body.global_rotation.y
	for i in sk.get_bone_count():
		var label := String(sk.get_bone_name(i)).to_lower().replace(".", "_")
		if label in ["eye_l", "eye_r"]:
			_eyes.append(i)
		if model.info.get("static", false):
			continue
		var prefix := label.get_slice("_", 0)
		if prefix not in ["foot", "hoof", "fist"] and not prefix.begins_with("tarsus") and not (prefix == "hand" and model.body.id == &"stalker"):
			continue
		var leg := Leg.new()
		leg.ankle = i
		leg.knee = sk.get_bone_parent(i)
		if leg.knee < 0:
			continue
		leg.hip = sk.get_bone_parent(leg.knee)
		if leg.hip < 0:
			continue
		var rest := sk.get_bone_global_rest(i)
		var at := rest.origin
		# Hooves and claws point directly at the contact. Boots rock nearer the instep.
		if rest.basis.y.y < -0.55:
			at -= rest.basis.y * at.y / rest.basis.y.y
		else:
			at.z -= minf(0.12, at.y * 0.55)
		at.y = 0.0
		leg.sole = rest.affine_inverse() * at
		leg.group = int(label.ends_with("_r")) ^ int(prefix in ["hoof", "fist", "hand", "tarsus2"])
		_legs.append(leg)
	sk.add_child(self)

func _process_modification_with_delta(delta: float) -> void:
	if not model or not model.body.alive or model._frozen:
		return
	var body := model.body
	var camera := get_viewport().get_camera_3d()
	var range_sq := camera.global_position.distance_squared_to(body.global_position) if camera else INF
	var quality := int(Settings.values.quality)
	var reach := 16.0 if quality >= 2 else 9.0
	var enabled: bool = quality > 0 and range_sq < reach * reach and model.is_visible_in_tree()
	var base: bool = model._action == &"" and body.state != Enemy.State.ATTACK
	if not enabled or not base or body.global_basis.y.y < 0.7:
		if _share > 0.0:
			_share = 0.0
			_up = Vector3.UP
			_gaze = Vector2.ZERO
			for leg in _legs:
				leg.pin = Vector3.INF
				leg.ground = Vector3.INF
				leg.stepping = 0.0
		return
	_share = minf(_share + delta * 8.0, 1.0 - smoothstep(reach * reach * 0.46, reach * reach, range_sq))
	var sk := get_skeleton()
	if _legs and _root >= 0:
		_feet(sk, body, minf(delta, 0.05))
	if _head >= 0:
		_look(sk, body, delta)

func _look(sk: Skeleton3D, body: Enemy, dt: float) -> void:
	var target := body.senses.target as Player
	if Coop.guest and body._fighting:
		target = model.watching
	var want := Vector2.ZERO
	if is_instance_valid(target) and (body._fighting or body.state == Enemy.State.HUNT):
		var dir := sk.global_transform.affine_inverse() * target.eye_position() - sk.get_bone_global_pose(_head).origin
		var yaw := atan2(-dir.x, -dir.z)
		want = Vector2(clampf(yaw, -0.48, 0.48), clampf(atan2(dir.y, Vector2(dir.x, dir.z).length()), -0.29, 0.32))
		want *= 1.0 - smoothstep(1.6, 2.7, absf(yaw))
	_gaze = _gaze.lerp(want, 1.0 - exp(-9.0 * dt))
	if _gaze.length_squared() < 0.00001:
		return
	_turn(sk, _head, _gaze * _share)
	for eye in _eyes:
		_turn(sk, eye, _gaze * 0.38 * _share)

func _turn(sk: Skeleton3D, bone: int, by: Vector2) -> void:
	var pose := sk.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.UP, by.x) * Basis(Vector3.RIGHT, by.y) * pose.basis
	sk.set_bone_global_pose(bone, pose)

func _feet(sk: Skeleton3D, body: Enemy, dt: float) -> void:
	var world := sk.global_transform
	var home := world.affine_inverse()
	var idle: bool = model.player.current_animation == &"idle"
	var yaw := body.global_rotation.y
	var turning := idle and absf(angle_difference(yaw, _last_yaw)) > 0.003
	_last_yaw = yaw
	_turn_time = maxf(0.0, _turn_time - dt)
	if turning and _turn_time <= 0.0:
		_turn_group ^= 1
		_turn_time = 0.17
		for leg in _legs:
			if leg.group == _turn_group:
				leg.stepping = _turn_time
				leg.start = leg.pin
	var space := body.get_world_3d().direct_space_state
	var origin := body.global_position
	var normal := Vector3.ZERO
	var slope := Vector3.ZERO
	var span := 0.0
	var stride := 2 if _legs.size() < 5 else 3
	_tick += 1
	var root := sk.get_bone_global_pose(_root)
	var pivot := Vector3.UP * body.body_height * 0.45
	var angle := Quaternion(Vector3.UP, (home.basis * _up).normalized())
	var tilt := Basis(Quaternion.IDENTITY.slerp(angle, _share * (0.54 if body.body_height < 0.8 else 0.16)))
	var shift := Transform3D(tilt, pivot - tilt * pivot)
	sk.set_bone_global_pose(_root, shift * root)
	var unshift := shift.affine_inverse()
	for n in _legs.size():
		var leg := _legs[n]
		var ankle := sk.get_bone_global_pose(leg.ankle)
		var sole := world * (unshift * (ankle * leg.sole))
		var lift := sole.y - origin.y
		var swinging := lift > 0.025 or leg.stepping > 0.0
		if swinging or leg.pin.distance_squared_to(sole) > 0.19 * 0.19:
			leg.pin = Vector3.INF
		if not swinging and leg.pin == Vector3.INF:
			leg.pin = sole
		var point := sole if swinging else leg.pin
		if leg.stepping > 0.0:
			leg.stepping = maxf(0.0, leg.stepping - dt)
			if leg.start != Vector3.INF:
				point = leg.start.lerp(sole, smoothstep(0.0, 0.17, 0.17 - leg.stepping))
			lift += 0.066 * sin(PI * leg.stepping / 0.17)
		if leg.ground == Vector3.INF or (_tick + n) % stride == 0:
			_ray.from = Vector3(point.x, origin.y + 0.48, point.z)
			_ray.to = _ray.from + Vector3.DOWN * 0.98
			var hit := space.intersect_ray(_ray)
			if not hit or hit.normal.y < 0.54:
				leg.ground = Vector3.INF
				leg.pin = Vector3.INF
				continue
			leg.normal = hit.normal
			leg.ground = hit.position
		normal += leg.normal
		var offset := leg.ground - origin
		if leg.normal.y > 0.995:
			slope -= Vector3(offset.x, 0, offset.z) * offset.y
			span += offset.x * offset.x + offset.z * offset.z
		point.y = leg.ground.y + maxf(0, lift) + 0.006
		var target := home * point
		var align := Quaternion(Vector3.UP, (home.basis * leg.normal).normalized())
		var basis := Basis(Quaternion.IDENTITY.slerp(align, _share)) * unshift.basis * ankle.basis
		var correction := target - (ankle.origin + basis * leg.sole)
		var goal := ankle.origin + correction.limit_length(0.24) * _share
		_reach(sk, leg, ankle, goal, basis)
	if normal.length_squared() > 0.001:
		normal = normal.normalized() + (slope / maxf(0.05, span)).limit_length(0.38)
		_up = _up.lerp(normal.normalized(), 1.0 - exp(-12.0 * dt)).normalized()

# Law of cosines in the animated knee plane. Rotate, never stretch, the two links.
func _reach(sk: Skeleton3D, leg: Leg, ankle: Transform3D, goal: Vector3, basis: Basis) -> void:
	var hip := sk.get_bone_global_pose(leg.hip)
	var knee := sk.get_bone_global_pose(leg.knee)
	var a := knee.origin - hip.origin
	var b := ankle.origin - knee.origin
	var axis := (goal - hip.origin).normalized()
	var out := a.slide((a + b).normalized()).slide(axis)
	if out.length_squared() < 0.0000001 or axis.is_zero_approx():
		return
	var length := clampf(hip.origin.distance_to(goal), absf(a.length() - b.length()) + 0.001, a.length() + b.length() - 0.001)
	var along := (a.length_squared() - b.length_squared() + length * length) / (2.0 * length)
	var bent := axis * along + out.normalized() * sqrt(maxf(0.0, a.length_squared() - along * along))
	hip.basis = Basis(Quaternion(a.normalized(), bent.normalized())) * hip.basis
	knee.origin = hip.origin + bent
	knee.basis = Basis(Quaternion(b.normalized(), (axis * length - bent).normalized())) * knee.basis
	ankle.origin = hip.origin + axis * length
	ankle.basis = basis
	sk.set_bone_global_pose(leg.hip, hip)
	sk.set_bone_global_pose(leg.knee, knee)
	sk.set_bone_global_pose(leg.ankle, ankle)
