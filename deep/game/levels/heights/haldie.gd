class_name HeightsHaldie extends Boss
# Happy Haldie, the company mascot: four metres of animatronic drill bit who only wants everyone to join in.
# His weak point is the engine behind the hatch in his back. It opens when he is dazed: by running into something
# solid, by the fairground's machines, or by himself when he lets the skitters out.

signal landed

const PARTY := [&"splash", &"sparks_big", &"embers"]
## He does not swim: whoever is in the lake or under the boards gets rock thrown at them from the promenade.
const PROM := Rect2(-52.0, -6.2, 109.0, 18.0)

var riding := false
var machine_wait := 0.0
var _slap: Attack
var _bounce: Attack
var _rockets: Attack
var _again := 0
var _hatch := 9.0
var _airborne := false
var _treat := 0.0

func _configure() -> void:
	id = &"haldie"
	title = "Happy Haldie"
	model = HeightsHaldieModel.new()
	max_health = 800.0
	walk_speed = 1.9
	run_speed = 3.7
	acceleration = 16.0
	turn_speed = 150.0
	mass = 9.0
	stagger_threshold = 300.0
	flinch_threshold = 120.0
	body_radius = 0.95
	body_height = 3.0
	eye_height = 2.4
	ring = 4.5
	blood = &"ichor"
	voice_pitch = 1.35
	senses.sight = 90.0
	senses.angle = 360.0
	senses.memory = 90.0
	charge_speed = 12.5
	charge_reach = 24.0
	stun_time = 3.6
	death_clips = [&"death_a"]
	_slap = Attack.make({clip = &"attack_a", damage = 22.0, far = 3.2, reach = 3.6, arc = 150.0, windup = 0.9, recovery = 0.9, cooldown = 1.4, force = 13.0,
		tracking = 0.6, needs_token = false, weight = 2.0, sound = &"foreman_attack"})
	_bounce = Attack.make({clip = &"attack_b", damage = 27.0, far = 6.0, reach = 2.4, arc = 360.0, windup = 1.2, recovery = 1.2, cooldown = 6.0, force = 12.0,
		tracking = 0.7, needs_token = false, lunge = 5.0, lunge_time = 0.4, sound = &"foreman_attack"})
	_rockets = Attack.make({clip = &"throw", damage = 17.0, near = 7.0, far = 40.0, windup = 1.0, active = 0.0, recovery = 0.8, cooldown = 4.2, tracking = 1.0,
		needs_token = false, sound = &"foreman_attack"})
	charge = Attack.make({clip = &"charge", damage = 31.0, near = 6.5, far = 26.0, reach = 1.9, arc = 140.0, windup = 1.25, cooldown = 7.5, force = 16.0, tracking = 0.85,
		needs_token = false, sound = &"foreman_rev"})
	attacks = [_slap, _bounce]

func puppet() -> HeightsHaldieModel:
	return model as HeightsHaldieModel

func targetable() -> bool:
	# Whoever joins again during his fight has not been told that he got down
	return alive and (not riding or _fighting)

func _physics_process(delta: float) -> void:
	machine_wait = maxf(machine_wait - delta, 0.0)
	if riding:
		# On the float he is scenery: waving, and not to be shot at
		model.move(0.0, delta)
		if puppet()._action == &"":
			model.play(&"dance")
		return
	puppet().hatch_open = move_toward(puppet().hatch_open, 1.0 if open > 0.0 or not alive else 0.0, delta * 4.0)
	super(delta)
	_treat -= delta
	if alive and _treat <= 0.0 and _crowd().any(func(p: Player) -> bool: return p.alive and _rivets(p) < 12):
		_treat = 22.0
		treat(16)

func _rivets(of: Player) -> int:
	var bag := Coop.supplies(of)
	return int(bag.reserve.get("rivets", 0)) + int(bag.loaded.get(&"rivet_gun", bag.loaded.get("rivet_gun", 0)))

func _crowd() -> Array[Player]:
	var me := HeightsParts.player(self)
	var out: Array[Player] = []
	if Coop.together():
		out = Coop.players()
	elif me:
		out.append(me)
	return out

## Of two, whoever has least to shoot with.
func _neediest() -> Player:
	var best: Player
	for p in _crowd():
		if p.alive and (not best or _rivets(p) < _rivets(best)):
			best = p
	return best

## Something for the crowd. He throws whatever is in his hopper, and it is mostly rivets. It lands near whoever he is playing with.
func treat(count: int, what := &"rivets") -> void:
	var map := get_world_3d().navigation_map
	var crowd := _neediest()
	var from := crowd.global_position if crowd and _dry(crowd.global_position) else global_position + forward() * 5.0
	var at := NavigationServer3D.map_get_closest_point(map, from + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 3.0)
	Pickup.drop(get_parent(), at + Vector3.UP * 0.6, what, count)
	Fx.burst(&"sparks", at + Vector3.UP * 0.4, Vector3.UP, 1.0)

## Down off the float to meet his public.
func jump_down(to: Vector3) -> void:
	var from := global_position
	_airborne = true
	model.play_attack(&"attack_b", 0.95)
	var t := create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_method(func(k: float) -> void: global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 1.6, 0.0, 1.0, 0.95)
	await t.finished
	_airborne = false
	riding = false
	velocity = Vector3.ZERO
	Fx.shake(0.8, to, 40.0)
	Fx.burst(&"dust", to, Vector3.UP, 2.6)
	Sfx.play(&"foreman_slam", to, 6.0)
	ShockRing.strike(self, to + Vector3.UP * 0.05, 6.0, 7.0)
	landed.emit()

func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	_hatch -= delta
	# Only where it can be seen: skitters let out behind a wall are no use to anybody
	if phase >= 2 and _hatch <= 0.0 and senses.visible and gap < 24.0:
		_let_out()
		return Vector3.ZERO
	if _dry(senses.last_known) and _wants_charge(gap) and begin(charge):
		return Vector3.ZERO
	if _rest <= 0.0 and senses.visible and gap > _rockets.near and _cooldowns.get(&"throw", 0.0) <= 0.0 and begin(_rockets):
		return Vector3.ZERO
	var pick := choose_attack(gap)
	if pick and begin(pick):
		_again = 1 if phase >= 3 and pick == _slap else 0
		return Vector3.ZERO
	if hold_off(gap):
		face(senses.last_known - global_position, delta)
		return Vector3.ZERO
	var to := senses.last_known
	if not _dry(to):
		var on := Vector2(to.x, to.z).clamp(PROM.position, PROM.end)
		to = Vector3(on.x, 0.0, on.y)
		if flat_distance(to) < 1.0:
			face(senses.last_known - global_position, delta)
			return Vector3.ZERO
	return walk_to(to, run_speed if gap > 6.0 or phase == 3 else lerpf(walk_speed, run_speed, 0.6), delta)

func _dry(at: Vector3) -> bool:
	return at.y > -0.6

func _windup(a: Attack) -> float:
	return super(a) * (0.85 if phase == 3 else 1.0)

func _strike(a: Attack) -> void:
	if a == _rockets:
		if not _struck.has(self):
			_struck[self] = true
			_throw_sweets()
		return
	if a == _bounce and not _struck.has(self):
		_struck[self] = true
		Fx.burst(&"dust", global_position, Vector3.UP, 2.4)
		Fx.shake(0.7, global_position, 26.0)
		Fx.rumble_at(global_position, 0.5, 1.0, 0.3, 22.0)
		Sfx.play(&"foreman_slam", global_position, 5.0)
		ShockRing.strike(self, global_position + Vector3.UP * 0.05, 12.0, 9.0 if phase == 1 else 12.0)
	super(a)

func _finish_attack(a: Attack) -> void:
	super(a)
	if a == _slap and _again > 0 and senses.target:
		_again -= 1
		_attack = _slap
		_attack_time = _windup(_slap) * 0.45
		_struck.clear()
		_to(State.ATTACK)
		model.play_attack(&"attack_a", _windup(_slap) * 0.55)
		model.tell(_windup(_slap) * 0.55)

## Sticks of rock, thrown to the crowd. They go off.
func _throw_sweets() -> void:
	for i: int in [1, 2, 3][phase - 1]:
		var to := senses.last_known + Vector3.UP * 0.2
		if senses.target is CharacterBody3D:
			to += (senses.target as CharacterBody3D).velocity * Vector3(1, 0, 1) * _tune(&"lead") * 0.7
		to += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.4 + i * 2.0)
		var s := Spit.lob(eye_position() + forward() * 1.2, to, self, 15.0, &"slag")
		s.damage = _rockets.damage * Tuning.value(&"enemy_damage")
	Sfx.play(&"foreman_throw", eye_position(), 2.0)

## The hatch bangs open, the skitters come out, and for a while everyone can see how he works.
func _let_out() -> void:
	_hatch = 21.0 if phase == 2 else 16.0
	open = 4.0
	dazed = 2.6
	_attack = null
	_to(State.STAGGER)
	model.play(&"vent")
	Fx.burst(&"black_smoke", global_position + Vector3.UP * 2.0 - forward() * 1.2, -forward(), 0.8)
	Sfx.play(&"steam", global_position + Vector3.UP * 2.0, 3.0)
	_party(phase - 1)

## Never more than two skitters about at once, or they are the fight and he is the scenery.
func _party(count: int) -> void:
	var out := get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.id == &"skitter" and e.is_hunting()).size()
	help(&"skitter", mini(count, 2 + int(Tuning.difficulty == Tuning.NIGHTMARE) - out))

## Something on the prom got the better of him.
func machine(damage: float, from: Vector3) -> void:
	if not alive or riding or machine_wait > 0.0 or _change > 0.0:
		return
	machine_wait = 6.0
	_charging = false
	take_hit(Hit.make(damage, &"machine", self, aim_point(), (global_position - from).normalized(), 6.0))
	if not alive or _change > 0.0:
		return
	dazed = stun_time + 0.8
	open = dazed
	_attack = null
	_to(State.STAGGER)
	model.play(&"stagger", model.length(&"stagger") / dazed)
	Fx.burst(&"sparks_big", aim_point(), Vector3.UP, 1.6)
	Fx.shake(0.6, global_position, 30.0)

func _opened() -> void:
	open = dazed

## Three phases and no fourth: left with a crumb of health he has to be knocked over, not begin again.
func _begin_phase() -> void:
	if phase > phase_marks.size():
		health = 1.0
		return
	super()

func _phase_started() -> void:
	puppet().broken = 0.45 if phase == 2 else 1.0
	_hatch = 7.0
	treat(16)
	if phase == 3 and _crowd().any(func(p: Player) -> bool: return Coop.supplies(p).injectors < 2):
		treat(1, &"injector")
	_party(1 + int(Tuning.difficulty == Tuning.NIGHTMARE))
	if phase == 3:
		run_speed = 4.4
		turn_speed = 185.0
		_bounce.cooldown = 5.0

func _soften(hit: Hit) -> float:
	if hit.kind == &"machine":
		return hit.damage
	if hit.part == &"weak" and open > 0.0:
		return hit.damage
	if hit.part == &"weak":
		hit.weak = false
		ping(hit)
		return hit.damage * 0.2
	if hit.kind == &"blast":
		return hit.damage * 0.8
	if hit.part == &"armour":
		ping(hit)
		return hit.damage * 0.25
	return hit.damage * (0.9 if open > 0.0 else 0.6)

func _bleed(hit: Hit) -> void:
	Fx.burst(&"sparks", hit.position, -hit.direction, 1.0 if hit.weak else 0.6)
	Sfx.play(&"hit_weak" if hit.weak else &"armour_ping", hit.position)

func speak(what: StringName) -> void:
	# He has one voice, and it is a recording
	var line: String = {alert = "haldie_hello", roar = "haldie_laugh", death = "haldie_down", stagger = "haldie_dizzy", vent = "hatch"}.get(what, "")
	if line and HeightsParts.sound(line):
		HeightsParts.play(self, line, Vector3.UP * 2.5, 2.0, [1.0, 0.9, 0.78][phase - 1], 90.0)

func _heavy_step() -> void:
	super()
	Sfx.play(&"foreman_step", global_position, -6.0, 1.3)
