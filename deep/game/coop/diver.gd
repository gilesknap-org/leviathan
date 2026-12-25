class_name CoopDiver extends Node3D
# The other player's body: a stand-in diver made in code until there is a real model. Limbs are
# placed by where the hands and feet should be, so it can hold any weapon and look anywhere.

const SUITS := ["9c4a26", "c0962a"]
const THIGH := 0.42
const SHIN := 0.44
const ARM := 0.29
const FOREARM := 0.29
const HIP := 0.92
## Where the right hand holds things, seen from the eye.
const HAND := Vector3(0.13, -0.25, -0.30)

var who: CoopPartner
var pose := &""
var pose_time := 0.0

var _chest := Node3D.new()
var _head := Node3D.new()
var _sight := Node3D.new()
var _limbs := {}
var _held: FpModel
var _held_id := &""
var _bones: Skeleton3D
var _grips: Array[int] = [-1, -1]
var _set_back := Vector3.ZERO
var _lamp := SpotLight3D.new()
var _glow: MeshInstance3D
var _phase := 0.0
var _stepped := false
var _swing := 0.0
var _kick := 0.0
var _fall := 0.0
var _low := 0.0
var _turn := 0.0
var _rope: MeshInstance3D
var _bolt: MeshInstance3D
var _bolt_light := OmniLight3D.new()
var _hum: Node

func setup(partner: CoopPartner, number: int) -> void:
	who = partner
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var suit := Build.paint(SUITS[number], 0.0, 0.85)
	var dark := Build.paint("2c2a28", 0.1, 0.8)
	var brass := Build.paint("b0803c", 0.85, 0.35)
	var steel := Build.paint("5d646a", 0.85, 0.45)
	add_child(_chest)
	Build.part(_chest, Build.ball(Vector3(0.44, 0.62, 0.33), 18), suit, Vector3(0, 0.3, 0))
	Build.part(_chest, Build.ball(Vector3(0.40, 0.34, 0.32), 16), suit, Vector3(0, 0.03, 0))
	Build.part(_chest, Build.tube(0.21, 0.21, 0.07, 20), dark, Vector3(0, 0.08, 0))
	Build.part(_chest, Build.tube(0.17, 0.235, 0.1, 20), brass, Vector3(0, 0.56, 0))
	for x: float in [-0.09, 0.09]:
		Build.part(_chest, Build.tube(0.075, 0.075, 0.46, 14), steel, Vector3(x, 0.3, 0.2))
		Build.part(_chest, Build.ball(Vector3.ONE * 0.15, 12), steel, Vector3(x, 0.53, 0.2))
		Build.part(_chest, Build.block(Vector3(0.045, 0.44, 0.02), 0.008), dark, Vector3(x * 1.4, 0.33, -0.165))
	Build.part(_chest, Build.block(Vector3(0.16, 0.12, 0.09), 0.02), steel, Vector3(0, 0.3, -0.17))
	_chest.add_child(_head)
	_head.position = Vector3(0, 0.74, 0)
	Build.part(_head, Build.ball(Vector3(0.34, 0.36, 0.35), 22), brass)
	Build.part(_head, Build.tube(0.115, 0.13, 0.05, 20), brass, Vector3(0, 0.0, -0.155), Vector3(-90, 0, 0))
	Build.part(_head, Build.ball(Vector3(0.21, 0.21, 0.06), 18), Build.paint("14242b", 0.3, 0.08), Vector3(0, 0, -0.17))
	for x: float in [-0.165, 0.165]:
		Build.part(_head, Build.tube(0.055, 0.06, 0.03, 14), brass, Vector3(x, 0.02, -0.02), Vector3(0, 0, 90))
	Build.part(_head, Build.block(Vector3(0.08, 0.07, 0.1), 0.015), steel, Vector3(0, 0.19, -0.07))
	var colour: Color = CoopPlayer.LAMPS[number]
	_glow = Build.part(_head, Build.ball(Vector3(0.065, 0.055, 0.03), 12), Build.paint(colour.to_html(false), 0.0, 0.2, 5.0), Vector3(0, 0.19, -0.125))
	_lamp.position = Vector3(0, 0.19, -0.16)
	_lamp.light_color = colour
	_lamp.light_energy = 3.2
	_lamp.spot_range = 20.0
	_lamp.spot_angle = 25.0
	_lamp.spot_angle_attenuation = 1.3
	_lamp.light_volumetric_fog_energy = 0.5
	_head.add_child(_lamp)
	add_child(_sight)
	for side in 2:
		_limb("arm%d" % side, suit, dark, 0.062, 0.052, ARM, FOREARM)
		_limb("leg%d" % side, suit, dark, 0.092, 0.068, THIGH, SHIN)
	_rope = Build.part(self, BoxMesh.new(), Build.paint("33312e", 0.8, 0.5))
	_bolt = Build.part(self, BoxMesh.new(), Fx._glow(Color("9fd0ff"), 5.0))
	for m: MeshInstance3D in [_rope, _bolt]:
		m.top_level = true
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt_light.light_color = Color("8ecbff")
	_bolt_light.omni_range = 8.0
	_bolt_light.visible = false
	add_child(_bolt_light)

func _limb(key: String, cloth: Material, end: Material, thick: float, thin: float, upper: float, lower: float) -> void:
	var a := Build.joint(self, key + "a")
	var b := Build.joint(self, key + "b")
	Build.part(a, Build.tube(thick, thin * 1.08, upper, 12), cloth, Vector3(0, -upper * 0.5, 0))
	Build.part(a, Build.ball(Vector3.ONE * thick * 2.1, 12), cloth)
	Build.part(b, Build.ball(Vector3.ONE * thin * 2.2, 12), end)
	Build.part(b, Build.tube(thin * 1.05, thin * 0.85, lower, 12), cloth, Vector3(0, -lower * 0.5, 0))
	if key.begins_with("leg"):
		Build.part(b, Build.block(Vector3(0.13, 0.11, 0.3), 0.035), end, Vector3(0, -lower - 0.0, -0.06))
	else:
		Build.part(b, Build.ball(Vector3(0.1, 0.12, 0.1), 12), end, Vector3(0, -lower - 0.03, 0))
	_limbs[key] = [a, b, upper, lower]

## Bend a limb so that it reaches from `from` to `to`, with the joint towards `pole`.
func _reach(key: String, from: Vector3, to: Vector3, pole: Vector3) -> void:
	var l: Array = _limbs[key]
	var upper: float = l[2]
	var lower: float = l[3]
	var way := to - from
	var gap := clampf(way.length(), absf(upper - lower) + 0.02, upper + lower - 0.005)
	way = way.normalized() if way.length() > 0.001 else Vector3.DOWN
	var bend := pole - way * pole.dot(way)
	bend = bend.normalized() if bend.length() > 0.001 else Vector3.FORWARD
	var along := (upper * upper - lower * lower + gap * gap) / (2.0 * gap)
	var knee := from + way * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	_point(l[0], from, knee, bend)
	_point(l[1], knee, from + way * gap, bend)

func _point(part: Node3D, from: Vector3, to: Vector3, front: Vector3) -> void:
	var up := (from - to).normalized()
	var ahead := (front - up * front.dot(up)).normalized()
	if ahead.length() < 0.5:
		ahead = Vector3.FORWARD
	part.transform = Transform3D(Basis(ahead.cross(up), up, -ahead).orthonormalized(), from)

# ---- every frame -------------------------------------------------------

func strike_pose(what: StringName, time: float) -> void:
	pose = what
	pose_time = time

func _process(delta: float) -> void:
	if not is_instance_valid(who) or not who.is_inside_tree():
		return
	var view := who.view
	var speed := Vector3(who.velocity.x, 0, who.velocity.z)
	var pace := speed.length()
	pose_time = maxf(pose_time - delta, 0.0)
	if pose_time <= 0.0:
		pose = &""
	var grounded := who.motor.on_ground
	_low = lerpf(_low, 0.42 if who.motor.crouched else 0.0, 1.0 - exp(-12.0 * delta))
	_fall = move_toward(_fall, 1.0 if who.down else 0.0, delta * 2.2)
	_kick = maxf(_kick - delta * 7.0, 0.0)
	_swing = maxf(_swing - delta * 2.6, 0.0)
	# The body turns after the head, and at once when walking.
	var off := wrapf(view.yaw - _turn, -PI, PI)
	_turn += off * (1.0 - exp(-(9.0 if pace > 0.5 or absf(off) > 0.8 else 1.5) * delta))
	rotation = Vector3(0, _turn, 0)
	_phase = fmod(_phase + pace * delta * (1.55 if pace > 5.5 else 1.95), TAU)
	_step_sounds(pace, grounded)
	var back := Basis(Vector3.UP, _turn).inverse()
	var going := back * speed
	var bob := absf(sin(_phase)) * 0.035 * clampf(pace / 4.0, 0.0, 1.0) if grounded else 0.0
	var hips := Vector3(0, HIP - _low + bob - 0.03 * clampf(pace / 6.0, 0.0, 1.0), 0)
	var lean := clampf(-going.z * 0.03, -0.15, 0.3) + _low * 0.5
	_chest.transform = Transform3D(Basis.from_euler(Vector3(-lean, 0, clampf(-going.x * 0.02, -0.12, 0.12))), hips)
	var gaze := back * Basis.from_euler(Vector3(view.pitch * 0.8, view.yaw, 0))
	_head.basis = _chest.basis.inverse() * gaze
	_legs(hips, going, pace, grounded)
	_sight.transform = Transform3D(back * Basis.from_euler(Vector3(view.pitch, view.yaw, 0)),
		_chest.transform * Vector3(0, 0.72, 0) + Vector3(0, 0, _kick * 0.05))
	_hold()
	_arms(pace)
	if _fall > 0.0:
		var t := ease(_fall, -1.8)
		transform = Transform3D(Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, t * 1.35), Vector3(0, t * 0.22, 0))
	else:
		position = Vector3.ZERO
	_lamp.visible = view.lamp_on
	_glow.visible = view.lamp_on
	_lines()

func _legs(hips: Vector3, going: Vector3, pace: float, grounded: bool) -> void:
	var way := going / pace if pace > 0.3 else Vector3.ZERO
	var stride := clampf(pace * 0.085, 0.0, 0.42)
	for side in 2:
		var x := -0.105 if side == 0 else 0.105
		var t := _phase + (0.0 if side == 0 else PI)
		var foot := Vector3(x, 0.07, 0.02) + way * cos(t) * stride + Vector3.UP * maxf(sin(t), 0.0) * clampf(pace * 0.05, 0.0, 0.22)
		if not grounded:
			foot = Vector3(x, 0.26 if side == 0 else 0.12, 0.12 if side == 0 else -0.1)
		_reach("leg%d" % side, hips + Vector3(x, -0.04, 0), foot, Vector3(x * 0.6, 0.1, -1))

func _arms(pace: float) -> void:
	for side in 2:
		var x := -1.0 if side == 0 else 1.0
		var shoulder := _chest.transform * Vector3(0.22 * x, 0.47, 0)
		var hand: Vector3
		if _held and who.flags & CoopPartner.MENU == 0:
			hand = _sight.transform * (HAND if side else Vector3(-0.02, -0.24, -0.52))
			if _bones and _grips[side] >= 0:
				hand = global_transform.affine_inverse() * _bones.global_transform * _bones.get_bone_global_pose(_grips[side]).origin
			if _held_id == &"spanner" and side == 0:
				hand = _idle_hand(x, pace)
		else:
			hand = _idle_hand(x, pace)
		if who.flags & CoopPartner.RELOADING and side == 0:
			hand = _chest.transform * Vector3(-0.12, 0.16 + sin(Time.get_ticks_msec() * 0.012) * 0.06, -0.3)
		if who.flags & CoopPartner.HOOK and side == 0:
			hand = shoulder + (global_transform.affine_inverse() * who.hook_at - shoulder).normalized() * 0.55
		hand = _pose_hand(side, x, shoulder, hand)
		_reach("arm%d" % side, shoulder, hand, Vector3(x * 0.7, -1.0, 0.5))

func _idle_hand(x: float, pace: float) -> Vector3:
	var swing := cos(_phase + (PI if x > 0.0 else 0.0)) * clampf(pace * 0.05, 0.0, 0.25)
	return _chest.transform * Vector3(0.3 * x, -0.04, -0.06 - swing)

func _pose_hand(side: int, x: float, shoulder: Vector3, hand: Vector3) -> Vector3:
	var t := Time.get_ticks_msec() / 1000.0
	match pose:
		&"wave":
			if side == 0:
				return shoulder + Vector3(-0.16 + sin(t * 11.0) * 0.14, 0.52, -0.08)
		&"wait":
			if side == 0:
				return shoulder + Vector3(0.02, 0.06, -0.54)
		&"five":
			if side == 0:
				return shoulder + Vector3(0.1, 0.42, -0.4)
		&"now":
			if side == 0:
				return shoulder + Vector3(0.0, 0.2 + 0.3 * absf(sin(t * PI)), -0.36)
		&"point":
			if side == 0:
				return shoulder + _sight.basis * Vector3(0.05, 0.02, -0.56)
	return hand

# ---- weapons -----------------------------------------------------------

func _hold() -> void:
	if who.weapon != _held_id:
		_held_id = who.weapon
		if _held:
			_held.queue_free()
			_held = null
		if _held_id and FpModel.find_model(_held_id):
			_held = FpModel.new()
			_sight.add_child(_held)
			_held.setup(_held_id, true)
			_find_grips()
	if _held:
		_held.visible = not who.down
		var t := sin(_swing * PI)
		_held.transform = Transform3D(Basis.from_euler(Vector3(-t * 1.2 + _kick * 0.1, t * 0.9, 0)), _set_back + Vector3(0.0, 0.06 * t, _kick * 0.06))
	if who.flags & CoopPartner.SWING and _swing <= 0.0:
		_swing = 1.0
		Sfx.play(&"spanner_swing", who.aim_point())

## The gear is modelled round a pair of hands. Bring its right one to where this body's right
## hand can be, and let both arms reach for the hands it was made for.
func _find_grips() -> void:
	_bones = null
	_grips = [-1, -1]
	_set_back = Vector3(0, 0, -0.06)
	var found := _held.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	_bones = found[0]
	_grips = [_bones.find_bone("hand_l"), _bones.find_bone("hand_r")]
	if _grips[1] >= 0:
		_set_back = HAND - _held.global_transform.affine_inverse() * _bones.global_transform * _bones.get_bone_global_pose(_grips[1]).origin

func muzzle() -> Vector3:
	return _held.muzzle.global_position if _held and _held.muzzle else who.eye_position() + who.view.forward() * 0.6

## Their gun went off. Tracers and holes come over by themselves; this is the body and the bang.
func shoot(id: StringName) -> void:
	_kick = 1.0
	Sfx.play(StringName(String(id).trim_suffix("_gun") + "_fire"), muzzle())

func _lines() -> void:
	var beam: bool = who.flags & CoopPartner.BEAM != 0
	_rope.visible = who.flags & CoopPartner.HOOK != 0
	_bolt.visible = beam and randf() > 0.15
	_bolt_light.visible = beam
	if beam and not is_instance_valid(_hum):
		_hum = Sfx.loop(&"arc_lance_loop", self)
	elif not beam and is_instance_valid(_hum):
		_hum.queue_free()
	if _rope.visible:
		_stretch(_rope, to_global(_chest.transform * Vector3(-0.2, 0.4, -0.3)), who.hook_at, 0.012)
	if beam:
		var from := muzzle()
		var end := who.eye_position() + who.view.forward() * 11.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(who.eye_position(), end, Layers.WORLD))
		if hit:
			end = hit.position
		_stretch(_bolt, from, end + Vector3(randf(), randf(), randf()) * 0.1, 0.03)
		_bolt_light.global_position = from.lerp(end, 0.4)
		_bolt_light.light_energy = randf_range(1.4, 3.0)

func _stretch(m: MeshInstance3D, from: Vector3, to: Vector3, width: float) -> void:
	var gap := from.distance_to(to)
	if gap > 0.05:
		m.global_transform = Transform3D(Fx._facing(to - from).scaled_local(Vector3(width, width, gap)), (from + to) * 0.5)

func _step_sounds(pace: float, grounded: bool) -> void:
	var up := sin(_phase * 2.0) > 0.0
	if up == _stepped:
		return
	_stepped = up
	if not up or pace < 1.0 or not grounded or who.down:
		return
	var ray := PhysicsRayQueryParameters3D.create(who.global_position + Vector3.UP * 0.3, who.global_position + Vector3.DOWN * 0.6, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var kind := &"water" if who.motor.water else (Surfaces.of(hit.collider) if hit else &"metal")
	Sfx.play(StringName("step_%s%s" % [kind, "_run" if pace > 5.5 else ""]), who.global_position, -8.0 if pace < 3.0 else -3.0)
