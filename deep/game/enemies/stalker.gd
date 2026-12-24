class_name Stalker extends Enemy
# Tall, eyeless and quiet. Hunts sound: strikes where it last heard you, not where you are.
# Feints, lunges, and slips away to come again when hurt.

const FEEL := 2.7

var _swipe: Attack
var _lunge: Attack
var _feint := -1.0
var _hurt_since := 0.0
var _away := Vector3.INF
var _circle_time := randf_range(1.5, 3.0)
var _click := 0.0

func _configure() -> void:
	id = &"stalker"
	max_health = 260.0
	walk_speed = 1.7
	run_speed = 7.4
	acceleration = 30.0
	turn_speed = 420.0
	mass = 1.5
	stagger_threshold = 95.0
	flinch_threshold = 26.0
	stagger_time = 1.0
	body_radius = 0.42
	body_height = 2.4
	eye_height = 2.0
	ring = 6.5
	blood = &"ichor"
	senses.eyeless = true
	senses.feel = FEEL
	senses.hearing = 1.45
	senses.sight = 30.0
	_swipe = Attack.make({clip = &"attack_a", damage = 24.0, far = 2.2, reach = 2.5, arc = 130.0, windup = 0.5, recovery = 0.55, cooldown = 0.9, force = 6.0, tracking = 0.4})
	_lunge = Attack.make({clip = &"attack_b", damage = 34.0, near = 3.0, far = 8.5, reach = 1.9, arc = 100.0, windup = 0.8, active = 0.12, recovery = 1.05, cooldown = 2.6,
		force = 11.0, lunge = 19.0, lunge_time = 0.3, tracking = 0.62, sound = &"stalker_lunge_tell"})
	attacks = [_swipe, _lunge]

func _ready_more() -> void:
	senses.memory = _tune(&"memory")

func heard(at: Vector3, source: Node, clarity: float) -> void:
	if is_hunting():
		# The freshest sound wins, whoever made it. That is what flares are for.
		if state != State.SPECIAL and (clarity > 0.12 or senses.stale > 0.5) and not (senses.visible and source != senses.target):
			senses.place(at)
		return
	super(at, source, clarity)
	if senses.awareness >= 1.0:
		alert(at)

func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	_circle_time -= delta
	_click -= delta
	if _click <= 0.0:
		_click = randf_range(1.2, 2.4)
		speak(&"click")
	if _feint > 0.0:
		return _run_feint(gap, delta)
	var fresh := senses.visible or senses.stale < 1.1
	if fresh and _rest <= 0.0:
		var pick: Attack = null
		if gap <= _swipe.far and _cooldowns.get(_swipe.clip, 0.0) <= 0.0:
			pick = _swipe
		elif gap >= _lunge.near and gap <= _lunge.far and _circle_time <= 0.0 and _cooldowns.get(_lunge.clip, 0.0) <= 0.0:
			if randf() < _tune(&"feints"):
				_circle_time = randf_range(0.7, 1.8)
				_feint = 0.55
				speak(&"hiss")
				return Vector3.ZERO
			pick = _lunge
		if pick and _path_is_clear() and begin(pick):
			_circle_time = randf_range(1.0, 2.6)
			return Vector3.ZERO
	if not fresh:
		# Lost the sound: go and stand where it was, listening.
		if gap > 1.6:
			return walk_to(senses.last_known, lerpf(walk_speed, run_speed, 0.45), delta)
		rotation.y += sin(state_time * 1.3) * delta * 1.6
		return Vector3.ZERO
	if gap > ring + 2.0:
		return walk_to(flank_point(gap), run_speed, delta)
	return circle(delta)

func _path_is_clear() -> bool:
	var from := global_position + Vector3.UP * 0.9
	var ray := PhysicsRayQueryParameters3D.create(from, senses.last_known + Vector3.UP * 0.9, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## Rush in and break off short, to draw a dash or a shot.
func _run_feint(gap: float, delta: float) -> Vector3:
	_feint -= delta
	if gap < 3.4:
		_feint = 0.0
		_slot_wait = 0.0
	return walk_to(senses.last_known, run_speed * 1.15, delta)

func _tick_attack(delta: float) -> Vector3:
	var a := _attack
	_attack_time += delta
	var windup := _windup(a)
	if _attack_time < windup * a.tracking:
		# It aims at the sound.
		face((senses.target.global_position if senses.visible and senses.target else senses.last_known) - global_position, delta)
	if _attack_time >= windup - (a.lunge_time * 0.6 if a.lunge > 0.0 else 0.0) and _attack_time <= windup + a.active:
		_strike(a)
	if _attack_time > windup + a.active:
		_finish_attack(a)
		return Vector3.ZERO
	return forward() * a.lunge if a.lunge > 0.0 and _attack_time > windup - a.lunge_time else Vector3.ZERO

func _react(hit: Hit, damage: float) -> void:
	super(hit, damage)
	_hurt_since += damage
	if _hurt_since > max_health * 0.27 and alive and state != State.SPECIAL:
		_hurt_since = 0.0
		_slip_away()

## Off into the dark, out of the target's sight if there is anywhere.
func _slip_away() -> void:
	AttackTokens.release(self)
	_away = global_position
	var top := -INF
	var space := get_world_3d().direct_space_state
	var from := senses.last_known + Vector3.UP * 1.5
	for i in 14:
		var a := randf() * TAU
		var at := reachable(global_position + Vector3(cos(a), 0, sin(a)) * randf_range(9.0, 20.0))
		var score := at.distance_to(senses.last_known) - at.distance_to(global_position) * 0.4
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + Vector3.UP * 1.2, Layers.WORLD)):
			score += 12.0
		if score > top:
			top = score
			_away = at
	speak(&"retreat")
	_attack = null
	_to(State.SPECIAL)

func _tick_special(delta: float) -> Vector3:
	var over := state_time > _tune(&"retreat_time")
	if over or (state_time > 1.0 and _stuck > 0.8):
		_stuck = 0.0
		_circle_time = randf_range(0.3, 1.2)
		_to(State.HUNT)
		return Vector3.ZERO
	if flat_distance(_away) > 1.2:
		return walk_to(_away, run_speed * 1.25, delta)
	face(senses.last_known - global_position, delta)
	return Vector3.ZERO

func _finish_attack(a: Attack) -> void:
	super(a)
	if a == _lunge:
		_slot_wait = 0.0

func is_charging() -> bool:
	return state == State.ATTACK and _attack == _lunge

func _chatter(_delta: float) -> void:
	pass
