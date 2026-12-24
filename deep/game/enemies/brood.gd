class_name Brood extends Boss
# The Brood Mother. Anchored; she fights with reach, not legs. Burst the sacs to stop her
# filling the room, then shoot what they were covering. Between phases she moves to the next
# Marker3D under `perches`.

@export var perches: Node3D

var _sweep: Attack
var _slam: Attack
var _spew: Attack
var _sacs: Array[StringName] = [&"sac_1", &"sac_2", &"sac_3", &"sac_4"]
var _lay := 5.0
var _perch_index := 0
var _moving := false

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
	body_radius = 1.9
	body_height = 4.4
	eye_height = 3.4
	senses.sight = 90.0
	senses.angle = 360.0
	senses.memory = 600.0
	breakable_parts = {&"sac_1": 48.0, &"sac_2": 48.0, &"sac_3": 48.0, &"sac_4": 48.0}
	_sweep = Attack.make({clip = &"attack_a", damage = 28.0, far = 7.5, reach = 8.5, arc = 130.0, windup = 1.0, recovery = 0.7, cooldown = 1.5, force = 13.0, height = 0.9,
		tracking = 0.5, needs_token = false, sound = &"brood_sweep_tell", weight = 2.0})
	_slam = Attack.make({clip = &"attack_b", damage = 36.0, far = 10.0, reach = 10.5, arc = 24.0, windup = 1.2, recovery = 1.0, cooldown = 2.6, force = 12.0, height = 3.0,
		tracking = 0.62, needs_token = false, sound = &"brood_slam_tell", weight = 2.0})
	_spew = Attack.make({clip = &"spit", damage = 12.0, near = 6.0, far = 40.0, windup = 1.15, active = 0.0, recovery = 0.7, cooldown = 4.6, tracking = 1.0,
		needs_token = false, sound = &"brood_spew_tell"})
	attacks = [_sweep, _slam]

func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	_lay -= delta * (0.4 + 0.2 * _sacs_left())
	if _lay <= 0.0 and _sacs_left() > 0:
		_lay = randf_range(9.0, 13.0)
		speak(&"lay")
		help(&"skitter", 1 + phase / 2 + int(Game.difficulty == Tuning.NIGHTMARE))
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
	if a == _spew:
		if _struck.has(self):
			return
		_struck[self] = true
		for i in 2 + phase:
			var to := senses.last_known + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.5 + i * 1.8)
			if senses.target is CharacterBody3D:
				to += (senses.target as CharacterBody3D).velocity * Vector3(1, 0, 1) * 0.6 * _tune(&"lead")
			Spit.lob(eye_position() + forward() * 1.6, to, self, 14.0).damage = _spew.damage
		voice(&"spitter_spit", eye_position(), 5.0)
		return
	if a == _slam and not _struck.has(self):
		_struck[self] = true
		var at := global_position + forward() * 6.0
		Fx.shake(0.8, at, 30.0)
		Fx.rumble_at(at, 0.5, 1.0, 0.3, 24.0)
		voice(&"brood_slam", at, 6.0)
		for i in 5:
			Fx.burst(&"dust", global_position + forward() * (2.5 + i * 1.8) + Vector3.UP * 0.1, Vector3.UP, 1.6)
		if phase >= 3:
			ShockRing.strike(self, Vector3(at.x, global_position.y + 0.05, at.z), 16.0, 10.0)
	super(a)

func _lost_part(part: StringName) -> void:
	Fx.explosion(model.part_position(part), 3.0, 30.0, self, &"blast", true)
	open = maxf(open, 3.0)
	health = maxf(health - 90.0, max_health * _next_mark() + 1.0)
	if _sacs_left() == 0:
		open = 9.0
		dazed = 3.5
		_to(State.STAGGER)
		model.play(&"stagger")

func _soften(hit: Hit) -> float:
	if hit.part.begins_with("sac"):
		return hit.damage * 0.4
	if hit.part in [&"weak", &"core", &"head"]:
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

func _climb(to: Node3D) -> void:
	_moving = true
	_change = 3.4
	_rest = 3.4
	speak(&"climb")
	model.hold(&"climb" if model.has_clip(&"climb") else &"idle")
	var from := global_transform
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(t: float) -> void:
		global_transform = from.interpolate_with(to.global_transform.orthonormalized(), t), 0.0, 1.0, 3.0).set_trans(Tween.TRANS_CUBIC)
	await tween.finished
	_moving = false
	model.release()
	Fx.shake(0.8, global_position, 40.0)

func _locomote(_wish: Vector3, delta: float) -> void:
	velocity = Vector3.ZERO
	model.move(0.0, delta)

func _physics_process(delta: float) -> void:
	# The base lets a cutscene pull everyone to the floor; she is fixed to her perch.
	if not Story.in_cutscene or not alive:
		super(delta)

func _moves_itself() -> bool:
	return _moving

func can_hook() -> bool:
	return false

func stagger() -> void:
	_poise = 0.0
