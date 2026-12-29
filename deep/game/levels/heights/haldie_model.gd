class_name HeightsHaldieModel extends EnemyModel
# The mascot is a machine, so he is posed by arithmetic: rigid pieces on joints, no skeleton.
# Clips are functions of 0..1; anything the enemy code asks for that is not here is ignored.

const LENGTH := {idle = 3.0, alert = 1.6, spawn = 1.2, attack_a = 1.5, attack_b = 1.9, throw = 1.7, charge = 1.4, charge_loop = 0.6, charge_end = 0.9,
	stagger = 2.4, roar = 2.0, hit = 0.4, vent = 3.2, death_a = 3.4, dance = 2.4}
## When the blow lands, as a share of the clip.
const CONTACT := {attack_a = 0.55, attack_b = 0.6, throw = 0.58, charge = 0.9}
const HIPS := 1.02

var root := Node3D.new()
var torso: Node3D
var drill: Node3D
var jaw: Node3D
var bow: Node3D
var hatch: Node3D
var core: Node3D
var flywheel: Node3D
var _parts := preload("res://levels/heights/haldie_parts.gd").new()
var eyes: Array[Node3D] = []
var pupils: Array[Node3D] = []
var lids: Array[Node3D] = []
var arms: Array[Node3D] = []
var fores: Array[Node3D] = []
var hands: Array[Node3D] = []
var legs: Array[Node3D] = []
var boots: Array[Node3D] = []
var _turning := 1.5
var hatch_open := 0.0
var broken := 0.0

var _clip := &"idle"
var _t := 0.0
var _rate := 1.0
var _held := false
var _walk := 0.0
var _pace := 0.0
var _dead := false
var _clock := 0.0
var _pose := {}

func setup(owner_body: Enemy) -> void:
	body = owner_body
	_silent = false
	add_child(root)
	torso = _piece("h_body", root, Vector3(0, HIPS, 0))
	drill = _piece("h_drill", torso, Vector3(0, 1.92, 0))
	jaw = _piece("h_jaw", torso, Vector3(0, 0.62, 0))
	bow = _piece("h_bow", torso, Vector3(0, 0.36, -1.0))
	core = _piece("h_core", torso, Vector3(0, 0.9, 0.86))
	flywheel = _piece("h_flywheel", core, Vector3.ZERO)
	hatch = _piece("h_hatch", torso, Vector3(-0.43, 0.9, 1.02))
	for s: float in [-1.0, 1.0]:
		var eye := _piece("h_eye", torso, Vector3(s * 0.34, 1.3, -0.88))
		eye.rotation.y = -s * 0.32
		eyes.append(eye)
		pupils.append(_piece("h_pupil", eye, Vector3(0, -0.03, -0.15)))
		lids.append(_piece("h_lid", eye, Vector3(0, 0.27, -0.12)))
		var arm := _piece("h_arm", torso, Vector3(s * 1.08, 1.35, 0))
		arms.append(arm)
		var fore := _piece("h_arm", arm, Vector3(0, -0.66, 0))
		fores.append(fore)
		var hand := _piece("h_glove", fore, Vector3(0, -0.7, 0))
		hand.scale.x = s
		hands.append(hand)
		var leg := _piece("h_leg", root, Vector3(s * 0.42, HIPS, 0))
		legs.append(leg)
		boots.append(_piece("h_boot", leg, Vector3(0, -0.88, 0)))
	_add_box(torso, Vector3(0, 0.85, 0), Vector3(0.98, 1.9, 0), &"body", 1.0)
	_add_box(torso, Vector3(0, 2.5, 0), Vector3(0.6, 0, 0), &"armour", 0.6)
	_add_box(torso, Vector3(0, 0.9, 0.9), Vector3(0.46, 0, 0), &"weak", 2.0)
	_glow.light_energy = 0.0
	_glow.omni_range = 5.0
	_glow.light_color = Color("ff8a2a")
	_glow.position = Vector3(0, 2.4, -1.4)
	_glow.visible = false
	add_child(_glow)
	_advance(0.0)

func _piece(name_: String, to: Node3D, at: Vector3) -> Node3D:
	return _parts.part(name_, to, at)

func has_clip(clip: StringName) -> bool:
	return LENGTH.has(clip)

func length(clip: StringName) -> float:
	return LENGTH.get(clip, 0.5)

func contact(clip: StringName) -> float:
	return length(clip) * CONTACT.get(clip, 0.45)

# Like the base class, each says what was asked of it: a guest's copy of him does it after the host's.
func play(clip: StringName, speed := 1.0) -> void:
	did.emit(&"play", [clip, speed])
	_start(clip, speed)

## Also what the base class plays clips with, for a flinch. It would look for an AnimationPlayer, and he has none.
func _start(clip: StringName, speed := 1.0) -> void:
	if not has_clip(clip):
		return
	_clip = clip
	_action = clip
	_t = 0.0
	_rate = speed / length(clip)
	_held = false
	_action_left = length(clip) / speed
	_contact_in = -1.0

func play_attack(clip: StringName, windup: float) -> void:
	did.emit(&"play_attack", [clip, windup])
	if not has_clip(clip):
		return
	_start(clip, contact(clip) / maxf(windup, 0.05))
	_contact_in = windup
	_action_left = windup + length(clip) - contact(clip)

func hold(clip: StringName) -> void:
	did.emit(&"hold", [clip])
	_start(clip)
	_held = true
	_action_left = 1000.0

func release() -> void:
	did.emit(&"release", [])
	_held = false
	_action_left = 0.0

func freeze(on: bool) -> void:
	did.emit(&"freeze", [on])
	_frozen = on

func move(speed: float, delta: float) -> void:
	if _dead:
		return
	_action_left -= delta
	if _contact_in > 0.0:
		_contact_in -= delta
		if _contact_in <= 0.0:
			_rate = 1.0 / length(_clip)
	if _action_left <= 0.0 and _action:
		_action = &""
		_clip = &"idle"
		_t = 0.0
		_rate = 1.0 / length(&"idle")
	_pace = lerpf(_pace, speed, 1.0 - exp(-6.0 * delta))
	_walk += speed * delta * 1.9
	_advance(delta)
	_spring(delta)

func die(hit: Hit) -> void:
	did.emit(&"die", _facts(hit))
	_glow.visible = false
	_start(&"death_a")
	_dead = true

func _process(delta: float) -> void:
	if _dead:
		_advance(delta)

func detach(_part: StringName, _direction: Vector3) -> void:
	pass

func restore(_part: StringName) -> void:
	pass

static func _ease(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)

## Everything below is the puppet show.
func _advance(delta: float) -> void:
	_clock += delta
	# Read off him here, and not set by what he thinks: a guest's copy of him does not think.
	var him := body as Boss
	hatch_open = move_toward(hatch_open, 1.0 if him.open > 0.0 or not him.alive else 0.0, delta * 4.0)
	var before := broken
	broken = [0.0, 0.45, 1.0][him.phase - 1]
	if before != broken:
		for part: Node3D in [torso, lids[1], jaw, drill]:
			(part.get_child(0) as MeshInstance3D).set_instance_shader_parameter(&"damage", broken)
	_t = _t + delta * _rate
	var t := fposmod(_t, 1.0) if _held or _clip == &"idle" or _clip == &"dance" else minf(_t, 1.0)
	var breath := sin(_clock * 2.1)
	var step := sin(_walk)
	var gait := clampf(_pace / 2.5, 0.0, 1.0)
	# Resting pose: hands out, bouncing a little, always delighted
	var lean := Vector3(-0.03 * gait, 0, step * 0.09 * gait)
	var lift := absf(cos(_walk)) * 0.1 * gait + breath * 0.012
	var mouth := 0.05 + 0.04 * breath
	var arm_l := Vector3(0.1 + step * 0.5 * gait, 0, -0.5)
	var arm_r := Vector3(0.1 - step * 0.5 * gait, 0, 0.5)
	var fore_l := Vector3(0.7, 0, 0)
	var fore_r := Vector3(0.7, 0, 0)
	var leg_l := Vector3(step * 0.55 * gait, 0, 0)
	var leg_r := Vector3(-step * 0.55 * gait, 0, 0)
	var whirl := 1.5
	var lid := 0.0
	match _clip:
		&"attack_a":
			# A great round slap across the front
			var back := _ease(t, 0.0, 0.42) * (1.0 - _ease(t, 0.48, 0.58))
			var over := _ease(t, 0.48, 0.6) * (1.0 - _ease(t, 0.75, 1.0))
			arm_r = arm_r.lerp(Vector3(0.4, 0, 2.1), back).lerp(Vector3(1.6, 0, -0.5), over)
			fore_r = fore_r.lerp(Vector3(0.25, 0, 0), maxf(back, over))
			lean.y = -0.6 * back + 0.75 * over
			mouth += 0.3 * back
		&"attack_b":
			# Jump, and land on the tip of his own enthusiasm
			var crouch := _ease(t, 0.0, 0.3) * (1.0 - _ease(t, 0.32, 0.42))
			var up := _ease(t, 0.32, 0.48) * (1.0 - _ease(t, 0.52, 0.6))
			var land := _ease(t, 0.58, 0.62) * (1.0 - _ease(t, 0.7, 0.95))
			lift += up * 1.5 - crouch * 0.3 - land * 0.25
			arm_l = arm_l.lerp(Vector3(0, 0, -2.6), up)
			arm_r = arm_r.lerp(Vector3(0, 0, 2.6), up)
			mouth += 0.4 * up
			leg_l.x += 0.5 * up
			leg_r.x -= 0.5 * up
		&"throw":
			var wind := _ease(t, 0.0, 0.45) * (1.0 - _ease(t, 0.52, 0.6))
			var go := _ease(t, 0.52, 0.62) * (1.0 - _ease(t, 0.72, 1.0))
			arm_r = arm_r.lerp(Vector3(-2.6, 0, 0.3), wind).lerp(Vector3(1.5, 0, 0.1), go)
			lean.x += 0.2 * wind - 0.25 * go
			mouth += 0.35 * go
		&"charge":
			var tip := _ease(t, 0.15, 0.7)
			lean.x -= 1.15 * tip
			lift -= 0.25 * tip
			arm_l = arm_l.lerp(Vector3(-1.2, 0, -0.5), tip)
			arm_r = arm_r.lerp(Vector3(-1.2, 0, 0.5), tip)
			whirl = lerpf(2.0, 34.0, tip)
			lid = 0.7 * tip
		&"charge_loop":
			lean.x -= 1.15
			lift -= 0.25 - absf(sin(_clock * 16.0)) * 0.08
			arm_l = Vector3(-1.2, 0, -0.5)
			arm_r = Vector3(-1.2, 0, 0.5)
			whirl = 34.0
			lid = 0.7
			leg_l.x = sin(_clock * 17.0) * 0.8
			leg_r.x = -leg_l.x
		&"charge_end":
			lean.x -= 1.15 * (1.0 - _ease(t, 0.0, 0.8))
			whirl = lerpf(34.0, 1.5, t)
		&"stagger", &"vent":
			var held := _ease(t, 0.0, 0.08) * (1.0 - _ease(t, 0.86, 1.0))
			lean += Vector3(-0.42 + sin(_clock * 3.0) * 0.08, 0, sin(_clock * 2.3) * 0.2) * held
			arm_l = arm_l.lerp(Vector3(0.2, 0, -0.15), held)
			arm_r = arm_r.lerp(Vector3(0.2, 0, 0.15), held)
			whirl = lerpf(1.5, 0.15, held)
			lid = 0.55 * held
			mouth += 0.3 * held
		&"roar", &"alert", &"dance":
			var joy := sin(t * PI)
			arm_l = arm_l.lerp(Vector3(0, 0, -2.5 + sin(_clock * 11.0) * 0.25), joy)
			arm_r = arm_r.lerp(Vector3(0, 0, 2.5 + sin(_clock * 11.0) * 0.25), joy)
			lift += absf(sin(_clock * 7.0)) * 0.16 * joy
			mouth += 0.42 * joy
			whirl = lerpf(1.5, 14.0, joy)
		&"death_a":
			var fall := _ease(t, 0.45, 0.8)
			lean += Vector3(1.45 * fall, 0, sin(_clock * 21.0) * 0.12 * (1.0 - fall))
			lift -= 0.55 * fall
			whirl = lerpf(20.0, 0.0, t)
			lid = fall
			arm_l = arm_l.lerp(Vector3(-0.4, 0, -1.4), fall)
			arm_r = arm_r.lerp(Vector3(-0.4, 0, 1.4), fall)
	if broken > 0.0:
		# The worse he gets, the more he twitches
		lean.z += (0.12 if fposmod(_clock, 1.7) < 0.09 else 0.0) * broken
		mouth += 0.2 * broken * maxf(sin(_clock * 23.0), 0.0) * (1.0 if fposmod(_clock, 2.9) < 0.5 else 0.0)
	_turning = lerpf(_turning, whirl, 1.0 - exp(-5.0 * delta))
	var k := 1.0 if delta == 0.0 else 1.0 - exp(-16.0 * delta)
	torso.rotation = torso.rotation.lerp(lean, k)
	torso.position.y = lerpf(torso.position.y, HIPS + lift, k)
	arms[0].rotation = arms[0].rotation.lerp(arm_l, k)
	arms[1].rotation = arms[1].rotation.lerp(arm_r, k)
	fores[0].rotation = fores[0].rotation.lerp(fore_l, k)
	fores[1].rotation = fores[1].rotation.lerp(fore_r, k)
	legs[0].rotation = legs[0].rotation.lerp(leg_l, k)
	legs[1].rotation = legs[1].rotation.lerp(leg_r, k)
	for i in 2:
		legs[i].position.y = HIPS + maxf(lift, -0.1)
		boots[i].rotation.x = -legs[i].rotation.x
	jaw.position.y = lerpf(jaw.position.y, 0.6 - clampf(mouth, 0.0, 0.5) * 0.45, k)
	drill.rotation.y -= _turning * delta
	hatch.rotation.y = lerp_angle(hatch.rotation.y, -2.2 * hatch_open, k)
	core.visible = hatch_open > 0.05
	flywheel.rotation.z = -drill.rotation.y * 5.0
	bow.rotation.z = sin(_clock * 1.6) * 0.05 + (sin(_clock * 30.0) * 0.2 if _turning > 20.0 else 0.0)
	var look := Vector3.ZERO
	if body.senses.target:
		look = (torso.global_transform.affine_inverse() * (body.senses.target as Node3D).global_position).normalized()
	for i in 2:
		var wander := Vector3(sin(_clock * (3.1 + i * 2.0)), cos(_clock * (2.3 + i)), 0) * 0.09 if _clip in [&"stagger", &"vent"] or broken > 0.6 and i == 1 else Vector3(clampf(look.x, -1, 1) * 0.1, clampf(look.y, -1, 1) * 0.08 - 0.03, 0)
		pupils[i].position = pupils[i].position.lerp(Vector3(wander.x, wander.y, -0.15), k)
		lids[i].position.y = lerpf(lids[i].position.y, 0.27 - 0.3 * lid - (0.2 * broken if i == 1 else 0.0), k)
