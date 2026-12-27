extends "res://cutscenes/own_eyes.gd"
# Three feeds are shut, somebody has come down to the ring, and what sleeps at the foot of the root wakes. No words.
# The case swells as she heaves in it; one rib splits and her light comes through; it goes, and she stands up out of it.
# Whoever is down here may have come from any side: the first and the last picture, and the two with a person in them, are worked
# out from where they stand, and left out where there is no room for a camera.

## Between her case and the light in it, and which way it splits: along the rib that looks at the south of the ring.
const CASE := Vector3(15.24, 0.0, 8.8)
const SPLIT := 33.0
## How small she lies in there. Her feet would stand outside it.
const CURLED := 0.74

const TURN := 1.5
const NOTICED := 3.75
const BURST := 5.0
const ROAR := 6.75
const BACK := 8.6

var _level: Node
var _brood: Brood
var _skin: ShaderMaterial
var _glow: OmniLight3D
var _front: OmniLight3D
## On her, once the case is out of the way, or she would be a shape before the dark.
var _kick: OmniLight3D
var _shaking := 0.0
var _heat := 0.0
var _gaze := Node3D.new()
var _mouth := Node3D.new()
var _flinch := 0.0
var _towards := 0.0

## Out from the heart along the bore, across towards the control deck, and up.
static func rig(r: float, l: float, y := 0.0) -> Vector3:
	return Vector3(0.86603 * r + 0.5 * l, y, 0.5 * r - 0.86603 * l)

func _init() -> void:
	length = 9.55

func _direct() -> void:
	no_mirrors()
	_level = Game.level
	_brood = _level.get("brood")
	add_child(_gaze)
	add_child(_mouth)
	var eye := marlow().view.camera.global_position
	var here := floor_at(eye.x, eye.z, marlow().global_position.y)
	_towards = toward(here, CASE)
	_dress()

	# Something moved behind you. The head goes round to it.
	_gaze.global_position = eye - marlow().view.camera.global_basis.z * 10.0
	act(0.0, _look_round.bind(eye))
	shot(0.0, eye, _gaze, {fov = marlow().view.camera.fov, fov_to = 58.0})
	sound(0.1, &"brood_idle", CASE + Vector3.UP * 2.0, 2.0)
	sound(0.9, &"membrane", CASE + Vector3.UP * 3.0, 0.0)

	# She heaves in it, three times, and every time it gives less.
	act(TURN, _curl_up)
	act(TURN, _clip.bind(&"birth", 1.0))
	for i in 3:
		act(TURN + 0.42 + i * 0.6, _heave.bind(0.14 + i * 0.13, 1.4 + i * 1.6))
	sound(TURN + 0.4, &"brood_birth", CASE + Vector3.UP * 2.0, 3.0)
	sound(TURN + 1.0, &"bone_crack", CASE + Vector3.UP * 2.0, 2.0)
	sound(TURN + 1.65, &"bone_crack", CASE + Vector3.UP * 2.5, 6.0)
	sound(TURN + 1.7, &"membrane", CASE + Vector3.UP * 2.5, 4.0)
	act(TURN + 1.6, _split)
	shot(TURN, rig(25.4, -6.4, 0.95), CASE + Vector3(0, 2.7, 0), {to = rig(23.6, -5.0, 1.15), look_to = CASE + Vector3(0, 2.9, 0), fov = 50.0, fov_to = 46.0, ease = 1.0})

	# Whoever came to look, in the light of it.
	var one := me(here, _towards)
	one.lit(marlow().view.lamp.visible)
	one.look(CASE + Vector3.UP * 3.0)
	one.suit.shaped.connect(_recoil.bind(one))
	var by := CoopPeople.beside(get_world_3d().direct_space_state, Transform3D(Basis(Vector3.UP, deg_to_rad(_towards)), here))
	var pal := other(by.origin, _towards)
	if pal:
		pal.lit(false)
		pal.look(CASE + Vector3.UP * 3.0)
		pal.suit.shaped.connect(_recoil.bind(pal))
	act(NOTICED + 0.3, _start_back.bind(0.2, 0.7))
	act(BURST + 0.05, _start_back.bind(1.0, 0.3))
	# With two, both of them from a little further off
	var them := (here + by.origin) * 0.5 if pal else here
	var off := 3.2 if pal else 2.5
	var face := _place_for(them + Vector3.UP * 1.72, [[off, -28.0], [off, 28.0], [off - 0.3, -50.0], [off - 0.3, 50.0]], -0.1)
	if face != Vector3.INF:
		var aim := them + Vector3.UP * (1.52 if pal else 1.62)
		shot(NOTICED, face, aim, {to = face.move_toward(aim, 0.25), fov = 44.0 if pal else 38.0, focus = off})
		_front = lamp(here + (CASE - here).normalized() * 2.6 + Vector3.UP * 1.1, Color("ffa868"), 0.0, 7.0)
	# It goes.
	var behind := _place_for(here + Vector3.UP * 2.1, [[-2.7, 17.0], [-2.7, -17.0], [-2.2, 25.0], [-2.2, -25.0]], 0.15)
	if behind != Vector3.INF and here.distance_to(CASE) < 24.0 and _sees(behind, CASE + Vector3.UP * 3.0) and _sees(behind, CASE + Vector3.UP * 5.5):
		shot(BURST - 0.3, behind, CASE + Vector3.UP * 2.6, {to = behind + Vector3.DOWN * 0.35, look_to = CASE + Vector3.UP * 3.8, fov = 40.0, fov_to = 42.0})
	else:
		shot(BURST - 0.3, rig(25.2, -6.1, 1.25), CASE + Vector3.UP * 2.7, {to = rig(26.1, -6.5, 1.2), look_to = CASE + Vector3.UP * 3.6, fov = 55.0})
	act(BURST, _open)
	act(BURST, _burst, true)
	sound(BURST, &"brood_alert", CASE + Vector3.UP * 3.0, 4.0)
	act(BURST + 1.42, _hooks)

	# Up, and at us. It pushes the picture back.
	act(ROAR, _roar)
	act(ROAR + 0.15, func() -> void: Sfx.play(&"brood_roar", _mouth.global_position, 4.0), true)
	act(ROAR + 0.25, _shake.bind(1.0))
	act(ROAR, func() -> void: _kick.position = rig(23.2, 1.6, 4.4))
	shot(ROAR, rig(25.2, -1.7, 1.5), _mouth, {to = rig(26.6, -2.0, 1.35), fov = 52.0, fov_to = 60.0, ease = 0.4})

	# And from where one has to deal with it.
	act(BACK, func() -> void: _gaze.global_position = eye.move_toward(CASE + Vector3.UP * 3.2, 10.0))
	shot(BACK, eye + (eye - CASE).normalized() * Vector3(0.12, 0, 0.12), _gaze, {to = eye, fov = 60.0, fov_to = marlow().view.camera.fov})

# ---- where there is room ------------------------------------------------

## A place for the camera some metres from `head` towards her (or away from her) and round by some degrees, from which `head` is seen.
func _place_for(head: Vector3, ways: Array, higher: float) -> Vector3:
	var to := ((CASE - head) * Vector3(1, 0, 1)).normalized()
	for way: Array in ways:
		var at: Vector3 = head + to.rotated(Vector3.UP, deg_to_rad(way[1])) * float(way[0]) + Vector3.UP * higher
		if _clear(at) and _sees(at, head):
			return at
	return Vector3.INF

func _clear(at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at
	query.collision_mask = Layers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _sees(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)).is_empty()

func _look_round(eye: Vector3) -> void:
	var from := (_gaze.global_position - eye).normalized()
	var to := (CASE + Vector3.UP * 3.0 - eye).normalized()
	if from.dot(to) < -0.98:
		from = from.rotated(Vector3.UP, 0.25)
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_method(func(t: float) -> void:
		_gaze.global_position = eye + from.slerp(to, t) * 10.0, 0.0, 1.0, TURN - 0.25)

# ---- her, and what she lies in ------------------------------------------

func _case() -> MeshInstance3D:
	return _level.find_child("Shell", true, false) as MeshInstance3D

func _dress() -> void:
	_skin = (load("res://levels/l5_engine/materials/infection.tres") as ShaderMaterial).duplicate()
	_skin.set_shader_parameter(&"tear_at", CASE)
	_skin.set_shader_parameter(&"tear_way", Vector2(sin(deg_to_rad(SPLIT)), cos(deg_to_rad(SPLIT))))
	_case().material_override = _skin
	EngineStill.let_go(_case())
	_glow = lamp(CASE + Vector3(0.3, 2.4, 0.6), Color("ff7a2c"), 0.0, 16.0, self, true)
	_glow.light_volumetric_fog_energy = 1.6
	_kick = lamp(CASE + rig(6.0, -2.6, 5.4), Color("ff9c5a"), 0.0, 13.0)
	_kick.light_volumetric_fog_energy = 0.0
	if is_instance_valid(_brood):
		# The rest of her sleeps until the fight; her body may move
		_brood.model.process_mode = Node.PROCESS_MODE_PAUSABLE

func _clip(clip: StringName, speed: float) -> void:
	if is_instance_valid(_brood):
		_brood.model._start(clip, speed)

## In the cut, and already on its way: the mouth opens in the picture.
func _roar() -> void:
	if is_instance_valid(_brood):
		var player := _brood.model.player
		var blend := player.playback_default_blend_time
		player.playback_default_blend_time = 0.35
		_clip(&"roar", 1.15)
		# Before this her head draws back into the root
		player.seek(0.8, true)
		player.playback_default_blend_time = blend

func _curl_up() -> void:
	if is_instance_valid(_brood):
		_brood.model.scale = Vector3.ONE * CURLED

func _heave(metres: float, light_: float) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(_swell, metres * 0.3, metres, 0.22).set_ease(Tween.EASE_OUT)
	t.tween_method(_swell, metres, metres * 0.45, 0.36).set_ease(Tween.EASE_IN_OUT)
	var l := create_tween().set_trans(Tween.TRANS_SINE)
	l.tween_property(self, "_heat", light_, 0.2)
	l.tween_property(self, "_heat", light_ * 0.45, 0.4)
	_shake(0.12 + metres * 0.4)

func _swell(metres: float) -> void:
	_skin.set_shader_parameter(&"swell", metres)

func _tear(share: float) -> void:
	_skin.set_shader_parameter(&"tear", share)

## The first rib.
func _split() -> void:
	create_tween().tween_method(_tear, 0.0, 0.42, NOTICED - TURN - 1.6 + 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(self, "_heat", 5.5, 1.2)
	Fx.burst(&"embers", CASE + Vector3(2.0, 2.6, 3.0), Vector3(0.5, 0.4, 0.8), 0.8)

## All of it, outwards.
func _open() -> void:
	create_tween().tween_method(_tear, 0.55, 1.25, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	create_tween().tween_method(_swell, 0.3, 2.4, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_heat = 9.0
	_glow.light_volumetric_fog_energy = 0.5
	create_tween().tween_property(self, "_heat", 2.6, 2.4).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_kick, "light_energy", 10.0, 0.5).set_trans(Tween.TRANS_SINE)
	_clip(&"slam", 1.0)
	if is_instance_valid(_brood):
		create_tween().tween_property(_brood.model, "scale", Vector3.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake(0.9)
	for i in 5:
		var a := deg_to_rad(SPLIT + (i - 2) * 28.0)
		var out := Vector3(sin(a), 0.35, cos(a))
		Fx.gibs(CASE + out * 3.0 + Vector3.UP * (1.2 + i % 3), out, 4, false, 7.0)
	Fx.burst(&"embers", CASE + Vector3.UP * 3.0, Vector3.UP, 2.0)

## The level's part: it falls away, and is gone whether or not anybody watched.
func _burst() -> void:
	var heart := _level.get_node_or_null("Play/TheHeart") as EngineHeart
	if heart:
		heart.crack()

## Her front hooks come down where the case ended.
func _hooks() -> void:
	Sfx.play(&"brood_slam", CASE + rig(4.4, 0.0), 4.0)
	for side: float in [-1.4, 1.4]:
		Fx.burst(&"dust", CASE + rig(4.6, side, 0.1), Vector3.UP, 2.2)
	_shake(0.7)

# ---- whoever is watching ------------------------------------------------

func _start_back(how_far: float, seconds: float) -> void:
	create_tween().tween_property(self, "_flinch", how_far, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## One arm up before the visor, and half a step back on the other foot.
func _recoil(who: CoopExtra) -> void:
	if _flinch < 0.01:
		return
	var suit := who.suit
	var k := _flinch
	var feet: Array[Transform3D] = [suit.at("foot_l"), suit.at("foot_r")]
	suit.turn("chest", Basis.from_euler(Vector3(0.16, 0.22, 0) * k))
	var tall := float(suit.info.eye_height)
	suit.reach(&"arm", 0, suit.limb("hand", 0).lerp(Vector3(-0.36, tall + 0.02, -0.36), k), Vector3(-1.0, -0.3, 0.1))
	suit.reach(&"arm", 1, suit.limb("hand", 1).lerp(Vector3(0.46, tall * 0.56, -0.12), k), Vector3(0.6, -0.2, 1.0))
	var step := Vector3(0, 0.12 * sin(k * PI), 0.34 * k)
	suit.reach(&"leg", 1, feet[1].origin + step, Vector3.FORWARD)
	suit.keep_foot(1, feet[1].basis)

# ---- the picture ---------------------------------------------------------

func _shake(amount: float) -> void:
	if not Settings.on(&"reduce_motion"):
		_shaking = maxf(_shaking, amount)

func _process(delta: float) -> void:
	_shaking = move_toward(_shaking, 0.0, delta * 1.1)
	var flicker := 1.0 + 0.12 * sin(_time * 31.0) + 0.09 * sin(_time * 47.0)
	_glow.light_energy = _heat * 2.2 * flicker
	_skin.set_shader_parameter(&"strain", _heat * 0.42 * flicker)
	if _front:
		_front.light_energy = _heat * 0.28 * flicker
	if is_instance_valid(_brood) and not _brood.model._silent:
		var at := _brood.model.mouth_position()
		_mouth.global_position = at if _mouth.position == Vector3.ZERO else _mouth.global_position.lerp(at, 1.0 - exp(-5.0 * delta))
	super(delta)

func _frame() -> void:
	super()
	if _shaking > 0.0:
		var hard := _shaking * _shaking * 0.045
		_camera.global_transform = _camera.global_transform * Transform3D(Basis.from_euler(Vector3(sin(_time * 53.0), sin(_time * 61.0 + 1.0), sin(_time * 43.0) * 1.4) * hard),
			Vector3(sin(_time * 57.0), sin(_time * 49.0 + 2.0), 0.0) * hard * 1.5)

func _settle() -> void:
	if is_instance_valid(_brood):
		_brood.model.scale = Vector3.ONE
		_brood.model.process_mode = Node.PROCESS_MODE_INHERIT
	if marlow():
		var up := CASE + Vector3.UP * 3.2 - marlow().global_position - Vector3.UP * PlayerMotor.EYE
		marlow().view.set_facing(deg_to_rad(_towards), atan2(up.y, Vector2(up.x, up.z).length()))
