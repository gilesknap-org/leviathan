extends SkeletonModifier3D
# Render pose only. Skeleton3D restores the animation before gameplay reads the bones.
# The ankle is not the sole. Each chain remembers the ground point in ankle space,
# preserving authored toe rolls, raised feet and the bend direction of the knee.

# One admission queue per viewport. Only rigs actually asking for a pose appear
# in it. Rank the last frame's requests so tree order doesn't favour a spawn.
# Age is multiplied by projected size. A small, distant actor still gets turns.
class Budget:
	const LIMIT_US := 400
	var frame := -1
	var waiting: Array = []
	var count := 0
	var spent := 0
	var allowance := LIMIT_US
	var refresh := 0
	var attacking := 0

	func begin(now: int) -> void:
		if frame == now:
			return
		frame = now
		spent = 0
		count = waiting.size() + attacking
		attacking = 0
		# Reserve the cost of reapplying local transforms, wounds and the
		# existing bone hider before admitting any more expensive IK work.
		allowance = maxi(95, LIMIT_US - 19 * count - 65)
		# A crowded frame usually has room for one full solve. A linear
		# selection avoids sorting every body, including those off screen.
		if count > 6 and now >= refresh:
			# Don't hold the limbs of distant actors between infrequent
			# solves. Let the original clip play and rotate secondary work.
			waiting.sort_custom(_nearer)
			for i in waiting.size():
				waiting[i].foreground = i < 4
			refresh = now + 8
		var left := allowance
		for slot in 3:
			var best = null
			var highest := -1.0
			for pose in waiting:
				if pose.turn != now and pose.priority > highest and (slot == 0 or pose.estimate <= left):
					best = pose
					highest = pose.priority
			if not best:
				break
			best.turn = now
			left -= best.estimate
			if left < 55 or count >= 9:
				break
		waiting.clear()

	func _nearer(a, b) -> bool:
		return a.distance < b.distance

var budget: Budget
var priority := 0.0
var foreground := false
var distance := INF
var estimate := 100
var turn := -1
var _served := -1
var in_view := true

func _enter_tree() -> void:
	var view := get_viewport()
	if not view.has_meta(&"_enemy_poses"):
		view.set_meta(&"_enemy_poses", Budget.new())
	budget = view.get_meta(&"_enemy_poses")

func _exit_tree() -> void:
	budget.waiting.erase(self)
	budget = null

class Leg:
	var hip: int
	var knee: int
	var ankle: int
	var sole: Vector3
	var toe := Vector3.ZERO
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
var reused := false
var solved_delta := 0.0
var _elapsed := 0.0
var _last_frame := -1
var _next := 0.0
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
		if prefix == "foot":
			for child in sk.get_bone_children(i):
				if String(sk.get_bone_name(child)).begins_with("toe"):
					var ball := sk.get_bone_global_rest(child).origin
					ball.y = 0.0
					leg.toe = rest.basis.inverse() * (ball - at) * 1.65
		leg.group = int(label.ends_with("_r")) ^ int(prefix in ["hoof", "fist", "hand", "tarsus2"])
		_legs.append(leg)
	estimate = 48 + 12 * _legs.size()
	sk.add_child(self)

func _process_modification_with_delta(delta: float) -> void:
	if not model or not model.body.alive or model._frozen:
		return
	# A synchronous skeleton query receives zero elapsed time. The ordinary
	# animation pass applies the corrections once, including their springs.
	if delta <= 0.0 and budget.count > 6:
		return
	reused = false
	solved_delta = 0.0
	var body := model.body
	var camera := get_viewport().get_camera_3d()
	var range_sq := camera.global_position.distance_squared_to(body.global_position) if camera else INF
	var quality := int(Settings.values.quality)
	var reach := 16.0 if quality >= 2 else 9.0
	var enabled: bool = quality > 0 and range_sq < reach * reach and model.is_visible_in_tree()
	var base: bool = model._action == &"" and body.state != Enemy.State.ATTACK
	var frame := Engine.get_process_frames()
	if not enabled or not base or body.global_basis.y.y < 0.7:
		if enabled and _last_frame != frame:
			_last_frame = frame
			budget.begin(frame)
			budget.attacking += 1
		reused = true
		model._posed.clear()
		_next = 0.0
		_elapsed = 0.0
		if _share > 0.0:
			_share = 0.0
			_up = Vector3.UP
			_gaze = Vector2.ZERO
			for leg in _legs:
				leg.pin = Vector3.INF
				leg.ground = Vector3.INF
				leg.stepping = 0.0
		if not enabled:
			model._motion._near = false
		elif model._action == &"hit" and body.state != Enemy.State.ATTACK and delta > 0.0:
			# Preserve the local recoil during the authored hit clip.
			model._motion.apply(delta)
		return
	# A modifier can run more than once for a single animation frame. Farther
	# from the camera, solve at 15–30 Hz while the clip continues at full rate.
	if frame != _last_frame:
		# Fetching a bone or drawing a second viewport can flush a zero-delta
		# pose before the ordinary skeleton update. Count frame time once.
		if delta <= 0.0:
			delta = get_process_delta_time()
		_elapsed += delta
		_next -= delta
		_last_frame = frame
		budget.begin(frame)
		if _served < 0:
			_served = frame - 1
		if budget.refresh <= frame + 1 or distance == INF:
			in_view = camera.is_position_in_frustum(body.global_position + Vector3.UP * body.body_height * 0.5)
			distance = range_sq * (0.85 if foreground else 1.0) if in_view else range_sq + 100.0
		priority = float(frame - _served) / (2.0 + sqrt(range_sq))
		if budget.count > 6 and not foreground:
			priority *= 0.19 if in_view else 0.08
		# Bound the wait even after a camera cut or an unusually big spawn.
		if frame - _served > 18:
			priority = frame - _served
		budget.waiting.append(self)
	var admitted := (budget.count <= 2 or turn == frame) and (budget.spent == 0 or budget.spent + estimate <= budget.allowance)
	if not admitted or (_next > 0.00001 and _share > 0.0):
		reused = true
		if budget.count > 6 and not foreground:
			if model._posed:
				model._posed.clear()
			return
		var sk := get_skeleton()
		var previous := model._posed
		for bone: int in previous:
			sk.set_bone_pose(bone, previous[bone])
		return
	var start := Time.get_ticks_usec()
	_served = frame
	model._posed.clear()
	delta = _elapsed
	solved_delta = delta
	_elapsed = 0.0
	_next = 0.001
	# Six contacts on dense terrain dominate a close pack. Keep full rate
	# inside 2.5 m. Behind the camera maintain the distant pose for shadows.
	var many := _legs.size() > 4
	if range_sq > 42.25 or (many and range_sq > 16.0) or camera.is_position_behind(body.global_position):
		_next = 1.0 / 15.0
	elif range_sq > 16.0 or (many and range_sq > 9.0):
		_next = 1.0 / 20.0
	elif range_sq > 9.0 or (many and range_sq > 6.25):
		_next = 1.0 / 30.0
	_share = minf(_share + delta * 8.0, 1.0 - smoothstep(reach * reach * 0.46, reach * reach, range_sq))
	var sk := get_skeleton()
	if _legs and _root >= 0 and (budget.count <= 6 or foreground):
		_feet(sk, body, minf(delta, 0.05), range_sq < 16.0)
	if _head >= 0:
		_look(sk, body, delta)
	model._motion.apply(delta)
	var cost := Time.get_ticks_usec() - start
	budget.spent += cost
	# Include a margin for secondary motion. An OS pause must not starve a rig.
	estimate = clampi((estimate * 3 + cost + 20) / 4, 55, 175)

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
	model.pose_bone(bone, pose)

func _feet(sk: Skeleton3D, body: Enemy, dt: float, close: bool) -> void:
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
	var stride := 1 if close or _next > 0.025 else 2
	_tick += 1
	var root := sk.get_bone_global_pose(_root)
	var pivot := Vector3.UP * body.body_height * 0.45
	var angle := Quaternion(Vector3.UP, (home.basis * _up).normalized())
	var tilt := Basis(Quaternion.IDENTITY.slerp(angle, _share * (0.54 if body.body_height < 0.8 else 0.16)))
	var shift := Transform3D(tilt, pivot - tilt * pivot)
	model.pose_bone(_root, shift * root)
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
		if leg.ground == Vector3.INF or ((_tick + n) % stride == 0 and (swinging or not idle or turning)):
			_ray.from = Vector3(point.x, origin.y + 0.48, point.z)
			_ray.to = _ray.from + Vector3.DOWN * 0.98
			var hit := space.intersect_ray(_ray)
			if not hit or hit.normal.y < 0.54:
				leg.ground = Vector3.INF
				leg.pin = Vector3.INF
				continue
			leg.normal = hit.normal
			leg.ground = hit.position
			# On a tread a boot can span two different heights. Only lift the
			# sole if the raised toe itself would otherwise enter the next step.
			if close and leg.normal.y > 0.995 and leg.toe != Vector3.ZERO:
				var offset := world.basis * unshift.basis * ankle.basis * leg.toe
				_ray.from += Vector3(offset.x, 0, offset.z)
				_ray.to = _ray.from + Vector3.DOWN * 0.98
				var edge := space.intersect_ray(_ray)
				if edge and edge.normal.y > 0.95:
					leg.ground.y = maxf(leg.ground.y, edge.position.y - maxf(0, offset.y))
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
	model.pose_bone(leg.hip, hip)
	model.pose_bone(leg.knee, knee)
	model.pose_bone(leg.ankle, ankle)
