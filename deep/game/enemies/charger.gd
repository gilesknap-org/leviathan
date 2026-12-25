class_name Charger extends Enemy
# Shared by big armoured things: a straight, committed charge that ends badly against a wall,
# and plates that turn shots from the front.

var charge: Attack
var charge_speed := 13.0
var charge_turn := 26.0
var charge_reach := 20.0
var stun_time := 2.7
## A charge that ends in a wall within this many metres got nowhere: from then on he wants the lane clear for his whole body. 0: he never learns.
var charge_least := 0.0
var _wary := false
## Seconds left of being dazed: armour open, no attacks.
var dazed := 0.0

var _run := 0.0
var _charging := false
var _heading := Vector3.FORWARD
var _hooves := 0.0

func _wants_charge(gap: float) -> bool:
	return charge and _rest <= 0.0 and senses.visible and gap >= charge.near and gap <= charge.far \
		and _cooldowns.get(charge.clip, 0.0) <= 0.0 and absf(senses.target.global_position.y - global_position.y) < 1.2 and _lane_clear()

func _lane_clear() -> bool:
	var space := get_world_3d().direct_space_state
	var to := senses.target.global_position
	for y: float in [0.6, 1.5]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * y, to + Vector3.UP * y, Layers.WORLD)):
			return false
	# With his own body, a step's height off the floor and only up to the target: whoever stands against a wall is still charged.
	# Not cast_motion: that leaves out what he touches already, and after a charge gone wrong he leans on the very rock.
	var way := to - global_position
	return not _wary or not test_move(global_transform.translated(Vector3.UP * 0.5), way - way.normalized() * 2.0)

func _tick_attack(delta: float) -> Vector3:
	if not charge or _attack != charge:
		return super(delta)
	_attack_time += delta
	var windup := _windup(charge)
	if senses.target and _attack_time < windup * charge.tracking:
		face(senses.target.global_position - global_position, delta, 2.2)
	if _attack_time >= windup:
		_heading = forward()
		_charging = true
		_run = 0.0
		_struck.clear()
		_to(State.SPECIAL)
		model.hold(&"charge_loop" if model.has_clip(&"charge_loop") else (&"charge" if model.has_clip(&"charge") else &"run"))
	return Vector3.ZERO

func _tick_special(delta: float) -> Vector3:
	if not _charging:
		return Vector3.ZERO
	if senses.target and state_time < 0.7:
		var to := (senses.target.global_position - global_position) * Vector3(1, 0, 1)
		var off := _heading.signed_angle_to(to.normalized(), Vector3.UP)
		_heading = _heading.rotated(Vector3.UP, clampf(off, -1, 1) * deg_to_rad(charge_turn) * delta).normalized()
	rotation.y = atan2(-_heading.x, -_heading.z)
	var before := global_position
	var speed := charge_speed * minf(0.35 + state_time * 2.6, 1.0) * _tune(&"speed")
	_strike(charge)
	if senses.target and _struck.has(senses.target):
		_run = maxf(_run, charge_reach - 2.5)
	if _hits_wall(speed * delta):
		_crash()
		return Vector3.ZERO
	velocity = Vector3(_heading.x * speed, velocity.y - GRAVITY * delta, _heading.z * speed)
	if is_on_floor():
		StepMove.climb(self, _heading * speed * delta, 0.42)
	move_and_slide()
	var moved := (global_position - before).length()
	_run += moved
	_hooves += moved
	model.move(speed, delta)
	if _hooves > 1.7:
		_hooves = 0.0
		_heavy_step()
	if _run > charge_reach or moved < speed * delta * 0.25 and state_time > 0.3:
		if moved < speed * delta * 0.25:
			_crash()
		else:
			_end_charge()
	return Vector3.ZERO

func _hits_wall(ahead: float) -> bool:
	var space := get_world_3d().direct_space_state
	for y: float in [0.8, 1.6]:
		var from := global_position + Vector3.UP * y
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + _heading * (body_radius + 0.25 + ahead), Layers.WORLD))
		if hit and absf((hit.normal as Vector3).dot(_heading)) > 0.45:
			if hit.collider.has_method("take_hit"):
				hit.collider.take_hit(Hit.make(200, &"blast", self, hit.position, _heading, 10.0))
				if hit.collider.is_queued_for_deletion():
					continue
			return true
	return false

func _crash() -> void:
	_charging = false
	dazed = stun_time
	var at := global_position + _heading * body_radius + Vector3.UP * 1.3
	Fx.burst(&"dust", at, -_heading, 2.2)
	Fx.burst(&"chips", at, -_heading, 1.6)
	Fx.shake(0.7, at, 22.0)
	Fx.rumble_at(at, 0.5, 1.0, 0.35, 18.0)
	Sfx.play(&"charge_crash", at, 5.0)
	Game.make_noise(at, 30.0, self)
	velocity = -_heading * 2.0
	_cooldown_charge()
	# Got nowhere: from here it would end the same way, so he walks for a while
	_wary = _run < charge_least
	if _wary:
		_cooldowns[charge.clip] *= 3.0
	_attack = null
	_to(State.STAGGER)
	model.play(&"stagger", model.length(&"stagger") / stun_time)
	speak(&"stagger")
	_opened()

func _end_charge() -> void:
	_charging = false
	_cooldown_charge()
	_rest = 0.9
	_attack = charge
	model.release()
	model.play(&"charge_end", 1.3)
	_to(State.RECOVER)

## After a charge, which leaves the way he was on: without this he goes back to where he left it, if whoever he hunts has not moved.
func _cooldown_charge() -> void:
	agent.target_position = senses.last_known
	_cooldowns[charge.clip] = _tune(&"charge_cooldown") * randf_range(0.85, 1.2)

## The armour just opened. Bosses use this.
func _opened() -> void:
	pass

func _physics_process(delta: float) -> void:
	dazed = maxf(dazed - delta, 0.0)
	stagger_time = maxf(dazed + state_time, 1.1) if state == State.STAGGER and dazed > 0.0 else 1.1
	super(delta)

func stagger() -> void:
	if _charging:
		return
	super()

func is_charging() -> bool:
	return _charging

func _moves_itself() -> bool:
	return _charging

func _die(hit: Hit) -> void:
	_charging = false
	super(hit)

## 1 for a hit from straight ahead, -1 from behind.
func frontness(hit: Hit) -> float:
	return -hit.direction.dot(forward())

func _heavy_step() -> void:
	Fx.shake(0.22, global_position, 13.0)
	Fx.rumble_at(global_position, 0.1, 0.5, 0.09, 13.0)

func ping(hit: Hit) -> void:
	hit.blocked = true
	Fx.burst(&"sparks", hit.position, -hit.direction, 0.7)
	Sfx.play(&"armour_ping", hit.position)
