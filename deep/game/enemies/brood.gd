class_name Brood extends Boss
# The Brood Mother. Anchored; she fights with reach, not legs. Burst the sacs to stop her
# filling the room, then shoot the head while she is down. Between phases, and when somebody
# keeps out of her reach, she moves to another Marker3D under `perches`. Every blow lands where
# the hooks and jaws are drawn, no further.

## The jaws in a neck strike, and either front hook in a slam: metres they reach round them.
const BITE := 1.0
## From the last joint of a front limb to its point.
const HOOK := 1.95
const SLAM_WIDE := 2.3
## Where the front hooks come down.
const SLAM_AT := 4.4
## The wave a slam sends along the floor.
const WAVE := 5.0
## The sweep starts at her right.
const SWEEP_FROM := 62.0
## Seconds out of reach before she comes after them.
const PATIENCE := 5.0
## The stretch of the climb clip that can be repeated ends here, and how long it is; see brood.json.
const HAUL_END := 1.8
const HAUL := 0.6

@export var perches: Node3D

var _bite: Attack
var _sweep: Attack
var _slam: Attack
var _spew: Attack
var _birth: Attack
var _sacs: Array[StringName] = [&"sac_1", &"sac_2", &"sac_3", &"sac_4"]
var _lay := 5.0
var _perch_index := 0
var _moving := false
var _haul: Tween
var _away := 0.0

func _configure() -> void:
	voice_pitch = 0.76
	voice_carry = 1.6
	id = &"brood"
	title = "The Brood Mother"
	max_health = 1500.0
	walk_speed = 0.0
	run_speed = 0.0
	turn_speed = 62.0
	mass = 50.0
	stagger_threshold = 420.0
	flinch_threshold = 140.0
	body_radius = 2.2
	body_height = 5.0
	eye_height = 4.0
	senses.sight = 90.0
	senses.angle = 360.0
	senses.memory = 600.0
	breakable_parts = {&"sac_1": 48.0, &"sac_2": 48.0, &"sac_3": 48.0, &"sac_4": 48.0}
	_bite = Attack.make({clip = &"attack_a", damage = 34.0, near = 4.0, far = 6.2, reach = 5.4, windup = 1.04, active = 0.12, recovery = 1.0, cooldown = 2.2, force = 12.0,
		tracking = 0.75, needs_token = false, sound = &"brood_strike_tell", weight = 2.0})
	_sweep = Attack.make({clip = &"attack_b", damage = 28.0, far = 5.4, reach = 5.6, windup = 1.22, active = 0.34, recovery = 0.9, cooldown = 1.8, force = 13.0, height = 0.9,
		tracking = 0.6, needs_token = false, sound = &"brood_sweep_tell", weight = 2.0})
	_slam = Attack.make({clip = &"slam", damage = 36.0, far = 8.6, reach = SLAM_AT + 0.6, windup = 1.42, recovery = 1.2, cooldown = 3.6, force = 12.0, height = 3.0,
		tracking = 0.7, needs_token = false, sound = &"brood_slam_tell"})
	_spew = Attack.make({clip = &"spit", damage = 7.0, near = 6.0, far = 40.0, windup = 1.28, active = 0.0, recovery = 0.9, cooldown = 5.0, tracking = 1.0,
		needs_token = false, sound = &"brood_spew_tell"})
	_birth = Attack.make({clip = &"birth", far = 90.0, windup = 2.8, active = 0.0, recovery = 1.0, cooldown = 0.0, tracking = 0.0, needs_token = false, sound = &"brood_lay"})
	attacks = [_bite, _sweep, _slam]

func _combat(delta: float) -> Vector3:
	if _moving:
		return Vector3.ZERO
	var gap := flat_distance(senses.last_known)
	var far := gap > SLAM_AT + WAVE
	_away = _away + delta if far else 0.0
	if _away > PATIENCE and _rest <= 0.0:
		_away = 0.0
		var nearer := _nearer_perch()
		if nearer:
			_climb(nearer)
			return Vector3.ZERO
	if far:
		_cooldowns[&"spit"] = _cooldowns.get(&"spit", 0.0) - delta * 0.35
	_lay -= delta * (0.4 + 0.2 * _sacs_left()) * (1.4 if far else 1.0)
	if _lay <= 0.0 and _sacs_left() > 0 and _rest <= 0.0 and begin(_birth):
		_lay = randf_range(9.0, 13.0)
		return Vector3.ZERO
	if _rest <= 0.0 and _cooldowns.get(&"spit", 0.0) <= 0.0 and gap > _spew.near and senses.visible and begin(_spew):
		return Vector3.ZERO
	var pick := choose_attack(gap)
	if pick and begin(pick):
		return Vector3.ZERO
	face(senses.last_known - global_position, delta)
	return Vector3.ZERO

func _sacs_left() -> int:
	return _sacs.filter(func(s: StringName) -> bool: return not lost.has(s)).size()

func _strike(a: Attack) -> void:
	if a in [_spew, _birth, _slam] and not _struck.has(self):
		_struck[self] = true
		if a == _spew:
			_throw_acid()
		elif a == _birth:
			_bear()
		else:
			_land_hooks()
	if a not in [_spew, _birth]:
		super(a)

func _touches(a: Attack, node: Node3D) -> bool:
	var here := global_transform.affine_inverse()
	var to := here * node.global_position
	var room: float = node.aim_radius()
	if to.y > a.height or to.y < -1.6:
		return false
	if a == _bite:
		var jaws := here * model.mouth_position()
		return Vector2(to.x - jaws.x, to.z - jaws.z).length() <= BITE + room
	if a == _slam:
		return to.z < 0.0 and -to.z <= a.reach + room and absf(to.x) <= SLAM_WIDE + room
	# Whatever the hook has passed over by now, coming round from her right.
	var hook := here * model.bone_position("claw_f_r", HOOK)
	var angle := atan2(to.x, -to.z)
	return Vector2(to.x, to.z).length() <= a.reach + room and angle < deg_to_rad(SWEEP_FROM) and angle > atan2(hook.x, -hook.z) - 0.1

func _throw_acid() -> void:
	for i in 2 + phase:
		var to := senses.last_known + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.5 + i * 1.8)
		if senses.target is CharacterBody3D:
			to += (senses.target as CharacterBody3D).velocity * Vector3(1, 0, 1) * 0.6 * _tune(&"lead")
		Spit.lob(model.mouth_position(), to, self, 14.0).damage = _spew.damage
	voice(&"spitter_spit", model.mouth_position(), 5.0)

func _bear() -> void:
	for s in _sacs:
		if not lost.has(s):
			Fx.burst(&"acid_haze", model.part_position(s), Vector3.UP, 1.4)
	help(&"skitter", 1 + phase / 2 + int(Game.difficulty == Tuning.NIGHTMARE))

func _land_hooks() -> void:
	var at := global_position + forward() * SLAM_AT
	Fx.shake(0.8, at, 30.0)
	Fx.rumble_at(at, 0.5, 1.0, 0.3, 24.0)
	voice(&"brood_slam", at, 6.0)
	for side: String in ["claw_f_l", "claw_f_r"]:
		var foot := model.bone_position(side, HOOK)
		Fx.burst(&"dust", Vector3(foot.x, at.y + 0.1, foot.z), Vector3.UP, 2.2)
	ShockRing.strike(self, at + Vector3.UP * 0.05, 16.0, WAVE if phase < 3 else WAVE * 2.0)

func _lost_part(part: StringName) -> void:
	Fx.explosion(model.part_position(part), 3.0, 30.0, self, &"blast", true)
	open = maxf(open, 3.0)
	health = maxf(health - 90.0, max_health * _next_mark() + 1.0)
	if _sacs_left() == 0:
		open = 9.0
		dazed = model.length(&"stagger")
		_attack = null
		_to(State.STAGGER)
		model.play(&"stagger")
	elif _attack == _birth and state == State.ATTACK:
		# Nothing comes of it.
		_attack = null
		_to(State.RECOVER)
		model.play(&"hit")

func _soften(hit: Hit) -> float:
	if hit.part.begins_with("sac"):
		return hit.damage * 0.4
	if hit.part == &"head":
		return hit.damage * (1.0 if open > 0.0 else 0.55)
	return hit.damage * (0.6 if open > 0.0 else 0.35)

func _phase_started() -> void:
	# The sacs grow back, fewer each time.
	for i in _sacs.size():
		if i < 4 - phase:
			lost.erase(_sacs[i])
			_part_damage.erase(_sacs[i])
			model.restore(_sacs[i])
	_lay = 3.0
	if perches and _perch_index < perches.get_child_count():
		var to: Node3D = perches.get_child(_perch_index)
		_perch_index += 1
		_climb(to)
		_change = _rest

## The perch that brings the target into reach, if there is one, but not on top of them.
func _nearer_perch() -> Node3D:
	var best: Node3D
	var least := flat_distance(senses.last_known) - 3.0
	for perch: Node3D in perches.get_children() if perches else []:
		var gap := Vector2(perch.global_position.x - senses.last_known.x, perch.global_position.z - senses.last_known.z).length()
		if gap < least and gap > body_radius + 2.0:
			least = gap
			best = perch
	return best

func _climb(to: Node3D) -> void:
	# One begun before this ends where she is now.
	if _haul:
		_haul.kill()
	_moving = true
	var from := global_transform
	var goal := to.global_transform.orthonormalized()
	var round_ := _goes_round(from.origin, goal.origin)
	# Her clip carries her some 15 m; one more round of hauling for every 7 beyond that.
	var hauls := clampi(ceili((_way(from.origin, goal.origin, round_) - 15.0) / 7.0), 0, 3) if model.has_clip(&"climb") else 0
	_rest = 3.4 + hauls * HAUL
	speak(&"climb")
	if model._action != &"roar":
		model.play(&"roar", 1.2)
	# Without a clip of its own the roar carries the move.
	if model.has_clip(&"climb"):
		model.hold(&"climb")
	# Arrive facing whoever she is fighting, whichever way up the perch is.
	var look := (senses.last_known - goal.origin).slide(goal.basis.y)
	if look.length() > 0.5:
		goal.basis = Basis.looking_at(look.normalized(), goal.basis.y)
	_haul = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var left := [hauls]
	_haul.tween_method(func(t: float) -> void:
		global_transform = from.interpolate_with(goal, t)
		if round_:
			global_position = _round(from.origin, goal.origin, t)
		if left[0] > 0 and model.player.current_animation == &"climb" and model.player.current_animation_position >= HAUL_END:
			left[0] -= 1
			model.player.seek(model.player.current_animation_position - HAUL), 0.0, 1.0, 3.0 + hauls * HAUL).set_trans(Tween.TRANS_CUBIC)
	_haul.tween_callback(func() -> void:
		_moving = false
		if model.has_clip(&"climb"):
			model.release()
		Fx.shake(0.8, global_position, 40.0))

## Killed on the way from one perch to another she lets go: down she comes, the right way up.
func _dying(hit: Hit) -> void:
	super(hit)
	if not _moving:
		return
	_haul.kill()
	_moving = false
	var ahead := forward() * Vector3(1, 0, 1)
	var upright := Quaternion(Basis.looking_at(ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD))
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(self, "quaternion", upright, 0.5).set_trans(Tween.TRANS_SINE)

## Perches may stand in a ring about the node that holds them. What is in the middle is not to be climbed through.
func _goes_round(a: Vector3, b: Vector3) -> bool:
	var from := Vector2(a.x, a.z) - _axis()
	var to := Vector2(b.x, b.z) - _axis()
	var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, from, to).length()
	return from.distance_to(to) > 3.0 and near < minf(from.length(), to.length()) * 0.75

func _axis() -> Vector2:
	return Vector2(perches.global_position.x, perches.global_position.z)

func _round(a: Vector3, b: Vector3, t: float) -> Vector3:
	var from := Vector2(a.x, a.z) - _axis()
	var to := Vector2(b.x, b.z) - _axis()
	var at := Vector2.from_angle(lerp_angle(from.angle(), to.angle(), t)) * lerpf(from.length(), to.length(), t) + _axis()
	return Vector3(at.x, lerpf(a.y, b.y, t), at.y)

func _way(a: Vector3, b: Vector3, round_: bool) -> float:
	var out := 0.0
	for i in 12:
		out += _round(a, b, i / 12.0).distance_to(_round(a, b, (i + 1) / 12.0))
	return out if round_ else a.distance_to(b)

func _locomote(_wish: Vector3, delta: float) -> void:
	velocity = Vector3.ZERO
	model.move(0.0, delta)

func _physics_process(delta: float) -> void:
	# The base lets a cutscene pull everyone to the floor; she is fixed to her perch.
	if not Story.in_cutscene or not alive:
		super(delta)

func can_hook() -> bool:
	return false

func stagger() -> void:
	_poise = 0.0
