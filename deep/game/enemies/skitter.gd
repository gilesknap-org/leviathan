class_name Skitter extends Enemy
# Pack hunter. Circles just outside the light, crawls walls and ceilings, leaps with a tell.

const FLY := 11.5

var _bite: Attack
var _leap: Attack
var _flying := false
var _hit_in_flight := false
var _climbing := false
var _normal := Vector3.UP
var _heading := Vector3.FORWARD
var _climb_wait := randf_range(1.0, 3.0)
var _climb_time := 0.0
var _wall_goal := Vector3.INF
var _dart := 0.0
var _dart_wait := randf_range(0.5, 2.0)

func _configure() -> void:
	id = &"skitter"
	max_health = 34.0
	walk_speed = 1.8
	run_speed = 6.9
	acceleration = 34.0
	turn_speed = 620.0
	mass = 0.45
	stagger_threshold = 26.0
	flinch_threshold = 8.0
	stagger_time = 0.8
	body_radius = 0.3
	body_height = 0.62
	eye_height = 0.42
	ring = 4.0
	gib_count = 5
	# Its other death leaves it standing on its legs, which reads as alive in a fight.
	death_clips = [&"death_a"]
	senses.sight = 22.0
	senses.angle = 200.0
	senses.hearing = 1.2
	_bite = Attack.make({clip = &"attack_a", damage = 9.0, near = 0.0, far = 1.25, reach = 1.25, arc = 110.0, windup = 0.34,
		recovery = 0.5, cooldown = 1.0, force = 2.0, height = 1.4})
	_leap = Attack.make({clip = &"leap", damage = 16.0, near = 2.4, far = 8.5, reach = 1.0, windup = 0.5, recovery = 0.6,
		cooldown = 1.0, force = 5.0, tracking = 0.9, sound = &"skitter_leap_tell"})
	attacks = [_bite, _leap]

func _combat(delta: float) -> Vector3:
	_climb_wait -= delta
	var fear := light_near(global_position)
	if fear != Vector3.ZERO:
		if randf() < delta * 2.0:
			speak(&"hiss")
		return walk_to(reachable(global_position + fear * 4.0), run_speed, delta)
	var gap := flat_distance(senses.last_known)
	var pick := choose_attack(gap)
	if pick and begin(pick):
		return Vector3.ZERO
	if _climb_wait <= 0.0 and _wall_goal == Vector3.INF and not is_instance_valid(_door):
		_climb_wait = randf_range(2.0, 4.0)
		if randf() < _tune(&"climb") and gap > 3.0:
			_wall_goal = _find_wall()
	if _wall_goal != Vector3.INF:
		var to := walk_to(_wall_goal, run_speed, delta)
		if _try_mount() or _stuck > 0.6 or state_time > 30.0:
			_wall_goal = Vector3.INF
		return to
	# Every so often one runs in low to bite, which is what the others were waiting for.
	_dart -= delta
	_dart_wait -= delta
	if _dart_wait <= 0.0 and gap < ring + 2.0:
		_dart_wait = randf_range(1.2, 2.6)
		if randf() < _tune(&"dart") and _may_press():
			_dart = 1.3
			speak(&"hiss")
	if _dart > 0.0 and senses.visible:
		return walk_to(_out_of_light(senses.last_known), run_speed * 1.1, delta)
	# Hold off on the edge of the lamp until there is room to strike.
	if senses.visible and gap < ring + 1.5 and gap > 1.6:
		return circle(delta)
	# Never straight down the barrel.
	var run := walk_to(_out_of_light(flank_point(gap)), run_speed, delta)
	return run.rotated(Vector3.UP, sin(state_time * 5.5 + _slot) * 0.75) if senses.visible and gap > 5.0 else run

## Heard first: too many feet, going over a door for the way in.
func _at_door() -> float:
	voice(&"pipe_scratch", global_position, 4.0)
	return HANDLE + 1.0

func _allowed(a: Attack) -> bool:
	if light_near(senses.target.global_position) != Vector3.ZERO:
		return false
	return a != _leap or senses.clear_to(senses.target)

func _limp() -> float:
	return super() * (0.78 if in_beam() else 1.0)

# ---- light -------------------------------------------------------------

## Direction out of the nearest flare's light, or ZERO outside it.
func light_near(at: Vector3) -> Vector3:
	var fear := _tune(&"light_fear")
	for flare: Node3D in get_tree().get_nodes_in_group(&"flare"):
		var away := at - flare.global_position
		if away.length() < flare.reach * fear:
			away.y = 0.0
			return away.normalized() if away.length() > 0.05 else Vector3.RIGHT
	return Vector3.ZERO

func _out_of_light(goal: Vector3) -> Vector3:
	var fear := _tune(&"light_fear")
	for flare: Node3D in get_tree().get_nodes_in_group(&"flare"):
		var away := (goal - flare.global_position) * Vector3(1, 0, 1)
		var edge: float = flare.reach * fear + 0.7
		if away.length() < edge:
			var mine := (global_position - flare.global_position) * Vector3(1, 0, 1)
			return reachable(flare.global_position + mine.normalized() * edge)
	return goal

func in_beam() -> bool:
	var player := senses.target as Player
	if not player or not player.view.lamp_on:
		return false
	var to := global_position - player.view.global_position
	return to.length() < 9.0 and player.view.forward().dot(to.normalized()) > 0.93

# ---- leaping -----------------------------------------------------------

func _tick_attack(delta: float) -> Vector3:
	if _attack != _leap:
		return super(delta)
	_attack_time += delta
	var windup := _windup(_leap)
	if senses.target and _attack_time < windup * _leap.tracking:
		_turn_to(senses.target.global_position, delta)
	if _attack_time >= windup:
		_launch()
	return Vector3.ZERO

func _turn_to(at: Vector3, delta: float) -> void:
	if _climbing:
		_heading = _heading.slerp((at - global_position).slide(_normal).normalized(), 1.0 - exp(-9.0 * delta)).normalized()
		_orient()
	else:
		face(at - global_position, delta)

func _launch() -> void:
	if not senses.target:
		_dismount()
		_finish_attack(_leap)
		return
	var aim: Vector3 = senses.target.global_position + Vector3.UP * 0.7
	var gap := global_position.distance_to(aim)
	var time := clampf(gap / FLY, 0.28, 0.65)
	var lead := (senses.target as CharacterBody3D).velocity * Vector3(1, 0, 1) * time * _tune(&"lead")
	var to := aim + lead - global_position
	_dismount()
	floor_snap_length = 0.0
	velocity = Vector3(to.x / time, to.y / time + GRAVITY * time * 0.5, to.z / time)
	rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	_flying = true
	_hit_in_flight = false
	_to(State.SPECIAL)

func _tick_special(delta: float) -> Vector3:
	if _climbing:
		_crawl(delta)
		return Vector3.ZERO
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if not _hit_in_flight:
		for node: Node3D in get_tree().get_nodes_in_group(&"combatant"):
			if node != self and node.targetable() and hostile_to(node) and global_position.distance_to(node.aim_point()) < 0.75 + node.aim_radius():
				_hit_in_flight = true
				deal(node, _leap)
				velocity = Vector3(velocity.x * -0.25, 2.0, velocity.z * -0.25)
				break
	if state_time > 0.12 and (is_on_floor() or state_time > 2.0):
		_flying = false
		floor_snap_length = 0.45
		Sfx.play(&"skitter_step", global_position)
		_finish_attack(_leap)
		_cooldowns[&"leap"] = _tune(&"leap_cooldown") * randf_range(0.8, 1.3)
	return Vector3.ZERO

func _moves_itself() -> bool:
	return _flying or _climbing

# ---- walls and ceilings ------------------------------------------------

func _find_wall() -> Vector3:
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var least := 6.0
	for i in 8:
		var dir := Vector3(cos(i * PI / 4), 0, sin(i * PI / 4))
		var low := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye_position(), eye_position() + dir * 6.0, Layers.WORLD))
		if not low or absf(low.normal.y) > 0.2 or low.collider.is_in_group(&"nav_ignore"):
			continue
		var up := eye_position() + Vector3.UP * 2.4
		var high := space.intersect_ray(PhysicsRayQueryParameters3D.create(up, up + dir * 6.5, Layers.WORLD))
		var gap := eye_position().distance_to(low.position)
		if high and gap < least:
			least = gap
			best = low.position - dir * 0.2
	return best

func _try_mount() -> bool:
	var dir := (_wall_goal - global_position) * Vector3(1, 0, 1)
	if dir.length() > 1.1:
		return false
	dir = dir.normalized() if dir.length() > 0.05 else forward()
	var hit := _ray(global_position + Vector3.UP * 0.35, dir, 1.2)
	if not hit or absf(hit.normal.y) > 0.3:
		return true
	mount(hit.position, hit.normal)
	return true

## Cling to a surface. Spawn points on walls use this too.
func mount(at: Vector3, normal: Vector3) -> void:
	_climbing = true
	_climb_time = 0.0
	_normal = normal
	_heading = (Vector3.UP if absf(normal.y) < 0.7 else forward()).slide(normal).normalized()
	global_position = at + normal * 0.04
	velocity = Vector3.ZERO
	_orient()
	_to(State.SPECIAL)
	# Clinging already counts as hunting, so alert() would skip this for one that arrives here.
	_set_fighting(true)

func _crawl(delta: float) -> void:
	_climb_time += delta
	var target := senses.target
	var speed := run_speed * 0.72 * _tune(&"speed")
	if target:
		var to := target.global_position - global_position
		var wish := to.slide(_normal)
		# Keep above head height while closing in along the wall.
		var above := global_position.y - target.global_position.y
		if absf(_normal.y) < 0.6:
			wish = wish.normalized() * 1.0 + Vector3.UP.slide(_normal) * clampf((2.9 - above) * 0.9, -1.0, 1.4)
		if wish.length() > 0.2:
			_heading = _heading.slerp(wish.normalized(), 1.0 - exp(-7.0 * delta)).normalized()
		var gap := global_position.distance_to(target.aim_point())
		if gap < 3.2:
			speed *= 0.25
		if gap > 2.0 and gap < 9.0 and _rest <= 0.0 and _climb_time > 0.7 and senses.visible \
				and _cooldowns.get(&"leap", 0.0) <= 0.0 and _allowed(_leap) and AttackTokens.request(target, self):
			_attack = _leap
			_attack_time = 0.0
			model.play_attack(&"leap", _windup(_leap))
			model.tell(_windup(_leap))
			attacking.emit(_leap)
			Sfx.play(&"skitter_leap_tell", global_position, 2.0)
			_to(State.ATTACK)
			return
	_heading = _heading.slide(_normal).normalized()
	var up := _normal
	var ahead := _ray(global_position + up * 0.22, _heading, 0.4 + speed * delta)
	if ahead:
		_normal = ahead.normal
		_heading = up.slide(_normal).normalized() if up.slide(_normal).length() > 0.1 else _heading.slide(_normal).normalized()
		global_position = ahead.position + _normal * 0.04
	else:
		var next := global_position + _heading * speed * delta
		var under := _ray(next + up * 0.3, -up, 0.8)
		if under:
			# Not slerp: between two all but equal directions it has no axis to turn about.
			_normal = _normal.lerp(under.normal, 0.35).normalized()
			global_position = under.position + under.normal * 0.04
		else:
			# Over an outside corner, or into thin air.
			var back := _ray(next - up * 0.25, -_heading, 0.7)
			if back and back.normal.y > -0.2:
				_normal = back.normal
				_heading = -up
				global_position = back.position + _normal * 0.04
			else:
				_drop()
				return
	if _normal.y > 0.75 and _climb_time > 0.4 or _climb_time > 9.0:
		_drop()
		return
	_orient()
	model.move(speed, delta)
	_footfalls(speed, delta)

func _ray(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * length, Layers.WORLD))

func _orient() -> void:
	if _heading.length() > 0.1 and absf(_heading.dot(_normal)) < 0.98:
		global_basis = global_basis.orthonormalized().slerp(Basis.looking_at(_heading, _normal), 0.3).orthonormalized()

func _drop() -> void:
	_dismount()
	_climb_wait = randf_range(3.0, 6.0)
	_to(State.HUNT if senses.target else State.SEARCH)

func _dismount() -> void:
	if not _climbing:
		return
	_climbing = false
	global_position += _normal * 0.3
	var ahead := -global_basis.z
	rotation = Vector3(0, atan2(-ahead.x, -ahead.z), 0)

func stagger() -> void:
	if _climbing:
		_dismount()
		velocity = _normal * 2.0
	if _flying:
		_flying = false
		floor_snap_length = 0.45
	super()

func _dying(_hit: Hit) -> void:
	_dismount()
	_flying = false

func aim_point() -> Vector3:
	return global_position + global_basis.y * 0.34

func eye_position() -> Vector3:
	return global_position + global_basis.y * eye_height

func is_charging() -> bool:
	return _flying

## Stiff legs would prop it up. It has a death clip that curls them.
func goes_limp(_hit: Hit) -> bool:
	return false
