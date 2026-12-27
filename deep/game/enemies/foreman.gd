class_name Foreman extends Boss
# Dunmore in the cutting exosuit. Plated, slow, methodical; each phase takes something off him.
# Openings: a charge into a wall, a plate torn off with the grapple, or his engine venting.

const VENT_DAMAGE := 2.4

var _saw: Attack
var _slam: Attack
var _slag: Attack
var _heat := 0.0
var _venting := false
var _combo := 0

func _configure() -> void:
	voice_pitch = 0.9
	voice_carry = 0.9
	id = &"foreman"
	title = "Foreman Dunmore"
	max_health = 1500.0
	walk_speed = 1.7
	run_speed = 3.9
	acceleration = 14.0
	turn_speed = 135.0
	mass = 8.0
	stagger_threshold = 260.0
	flinch_threshold = 90.0
	body_radius = 1.25
	body_height = 3.4
	eye_height = 2.7
	ring = 4.0
	senses.sight = 60.0
	senses.angle = 360.0
	senses.memory = 60.0
	charge_speed = 12.0
	charge_least = 4.5
	stun_time = 3.2
	plates = [&"plate_chest", &"plate_arm_l", &"plate_arm_r", &"plate_back"]
	_saw = Attack.make({clip = &"attack_a", damage = 26.0, far = 3.9, reach = 2.7, arc = 130.0, windup = 0.85, recovery = 0.7, cooldown = 1.1, force = 11.0,
		lunge = 6.5, lunge_time = 0.32, tracking = 0.6, needs_token = false, sound = &"foreman_saw_tell", weight = 2.0})
	_slam = Attack.make({clip = &"attack_b", damage = 32.0, far = 4.8, reach = 3.2, arc = 80.0, windup = 1.1, recovery = 1.2, cooldown = 5.0, force = 13.0,
		tracking = 0.6, needs_token = false, sound = &"foreman_slam_tell"})
	_slag = Attack.make({clip = &"throw", damage = 18.0, near = 7.0, far = 30.0, windup = 1.5, active = 0.0, recovery = 0.8, cooldown = 4.5, tracking = 1.0,
		needs_token = false, sound = &"foreman_slag_tell"})
	charge = Attack.make({clip = &"charge", damage = 33.0, near = 6.0, far = 24.0, reach = 1.9, arc = 140.0, windup = 1.25, cooldown = 7.0, force = 17.0, tracking = 0.85,
		needs_token = false, sound = &"foreman_rev"})
	attacks = [_saw, _slam]

func _ready_more() -> void:
	super()
	if Coop.active:
		var arms := ForemanArms.new()
		arms.name = "Arms"
		add_child(arms)

func _combat(delta: float) -> Vector3:
	model.spin(2.0 if _rest > 0.0 else 4.0)
	var gap := flat_distance(senses.last_known)
	_heat += delta * (1.0 if phase < 3 else 1.3)
	if phase >= 2 and _heat > 16.0:
		_vent()
		return Vector3.ZERO
	if _wants_charge(gap) and begin(charge):
		return Vector3.ZERO
	if phase >= 2 and _rest <= 0.0 and senses.visible and gap > _slag.near and _cooldowns.get(&"throw", 0.0) <= 0.0 and begin(_slag):
		return Vector3.ZERO
	var pick := choose_attack(gap)
	if pick and begin(pick):
		_combo = 1 if phase >= 3 and pick == _saw else 0
		return Vector3.ZERO
	if hold_off(gap):
		face(senses.last_known - global_position, delta)
		# Room to swing, and to be seen whole.
		return -forward() * walk_speed if gap < 3.0 else Vector3.ZERO
	return walk_to(senses.last_known, run_speed if gap > 6.0 or phase == 3 else lerpf(walk_speed, run_speed, 0.55), delta)

## He leans a long way over whoever he is fighting.
func hold_off(gap: float) -> bool:
	return senses.visible and gap < 3.7

func _windup(a: Attack) -> float:
	return super(a) * (0.82 if phase == 3 else 1.0)

func _strike(a: Attack) -> void:
	if a == _slag:
		if not _struck.has(self):
			_struck[self] = true
			_throw_slag()
		return
	if a == _slam and not _struck.has(self):
		_struck[self] = true
		var at := global_position + forward() * 2.0
		Fx.burst(&"chips", at, Vector3.UP, 2.0)
		Fx.burst(&"dust", at, Vector3.UP, 2.4)
		Fx.shake(0.75, at, 26.0)
		Fx.rumble_at(at, 0.5, 1.0, 0.3, 22.0)
		voice(&"foreman_slam", at, 5.0)
		ShockRing.strike(self, Vector3(at.x, global_position.y + 0.05, at.z), 17.0, 9.0 if phase == 1 else 12.0)
	super(a)

func _finish_attack(a: Attack) -> void:
	super(a)
	if a == _saw and _combo > 0 and senses.target:
		# In the last phase the saw comes back the other way.
		_combo -= 1
		_attack = _saw
		_attack_time = _windup(_saw) * 0.4
		_struck.clear()
		_to(State.ATTACK)
		model.play_attack(&"attack_a", _windup(_saw) * 0.6)
		model.tell(_windup(_saw) * 0.6)
		voice(_saw.sound, eye_position(), 2.0)

func _throw_slag() -> void:
	var count := 1 if phase == 2 else 3
	for i in count:
		var to := senses.last_known + Vector3.UP * 0.2
		if senses.target is CharacterBody3D:
			to += (senses.target as CharacterBody3D).velocity * Vector3(1, 0, 1) * _tune(&"lead") * 0.7
		to += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.4 + i * 2.2)
		var s := Spit.lob(model.bone_position("grip_bone") + forward() * 0.4, to, self, 15.0, &"slag")
		s.damage = _slag.damage * Tuning.value(&"enemy_damage")
	voice(&"foreman_throw", eye_position(), 3.0)

## The engine overheats: he stops, steam pours out, the parasite is bare.
func _vent() -> void:
	_heat = 0.0
	_venting = true
	dazed = _tune(&"vent_time")
	model.spin(0.0)
	open = dazed
	_attack = null
	_to(State.STAGGER)
	model.play(&"vent" if model.has_clip(&"vent") else &"stagger", model.length(&"stagger") / dazed)
	speak(&"vent")
	Fx.burst(&"black_smoke", eye_position() - forward() * 0.6, Vector3.UP, 0.8)

func _opened() -> void:
	open = dazed
	model.spin(0.0)

## Two players have him by the arm (coop/puzzles/foreman_arms.gd): on his knees for so long, and open. False if he cannot be now.
func brought_down(time: float) -> bool:
	if not alive or _change > 0.0 or dazed > 0.0:
		return false
	if _charging:
		_cooldown_charge()
	_charging = false
	_attack = null
	dazed = time
	velocity = Vector3.ZERO
	_to(State.STAGGER)
	model.play(&"stagger", model.length(&"stagger") / time)
	speak(&"stagger")
	Fx.burst(&"dust", global_position, Vector3.UP, 1.8)
	Fx.shake(0.5, global_position, 20.0)
	Sfx.play(&"charge_crash", global_position, 2.0)
	_opened()
	return true

func _plate_torn(p: StringName) -> void:
	open = maxf(open, 2.5)
	if alive and (p == &"plate_back" or _hanging() == &""):
		_charging = false
		dazed = 2.4
		_to(State.STAGGER)
		model.play(&"stagger")

func _phase_started() -> void:
	_heat = 6.0
	help(&"skitter", int(_tune(&"summon")) + (1 if phase == 3 else 0))
	if phase == 3:
		run_speed = 5.2
		turn_speed = 175.0
		_slam.cooldown = 3.5

func _soften(hit: Hit) -> float:
	var weak := hit.part in [&"head", &"parasite"] or hit.part.begins_with("core")
	if weak and open > 0.0:
		return hit.damage
	if hit.kind == &"blast":
		return hit.damage * 0.9
	if hit.part.begins_with("core"):
		# Bared for good once its plate is gone.
		return hit.damage * 0.8
	var bare := lost.size() / float(plates.size())
	var share := lerpf(0.3, 0.75, bare) * (1.25 if weak else 1.0)
	if share < 0.5 and open <= 0.0:
		ping(hit)
		hit.weak = false
	return hit.damage * minf(share + (0.25 if open > 0.0 else 0.0), 1.0)
