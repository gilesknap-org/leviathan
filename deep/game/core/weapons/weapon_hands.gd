class_name WeaponHands extends Node3D
# Holds the first-person models and gives them weight: sway, bob, recoil, sprint, aim, equip.

## Visual layer of everything held, so the lamp can skip it.
const LAYER := 1 << 1

const REST := {
	&"rivet_gun": Vector3(0.21, -0.2, -0.42), &"breacher": Vector3(0.2, -0.22, -0.38),
	&"arc_lance": Vector3(0.22, -0.23, -0.4), &"spanner": Vector3(0.3, -0.26, -0.45),
}
const AIMED := {
	&"rivet_gun": Vector3(0, -0.128, -0.36), &"breacher": Vector3(0, -0.11, -0.34), &"arc_lance": Vector3(0.04, -0.2, -0.36),
}

## Rear sight, front sight (x right, y forward, z up on the weapon) and distance from the eye.
const SIGHTS := {
	&"rivet_gun": [Vector3(0.004, -0.01, 0.119), Vector3(0, 0.32, 0.1245), 0.27],
}
## Brings the drawn swing's contact to Spanner.CONTACT.
const SWING_RATE := 1.35
## What everything turns about when it sways: roughly the wrist.
const WRIST := Vector3(0.18, -0.2, -0.35)

var player: Player
var models := {}
var shown := &""

var _off_hand := Node3D.new()
var _injector: Node3D
var _flare: Node3D
var _hook: Node3D
var _gesture := &""
var _gesture_time := 0.0
var _gesture_span := 1.0
var _own := &""
var _borrow := 0.0
var _butting := false
var _sway := Vector2.ZERO
var _kick := Vector3.ZERO
var _kick_speed := Vector3.ZERO
var _twist := 0.0
var _lower := 1.0
var _lower_to := 0.0
var _lower_rate := 4.0
var _run := 0.0
var _swing := -1.0
var _swing_span := 0.5
var _swing_side := 1.0
var _reload := 0.0
var _sighted := {}
var _flash := MeshInstance3D.new()
var _flash_time := 0.0

func setup(owner_player: Player) -> void:
	player = owner_player
	add_child(_off_hand)
	_build_off_hand()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.34
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load("res://core/fx/tex/flash.png")
	mat.albedo_color = Color(3, 3, 3)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.use_z_clip_scale = true
	mat.z_clip_scale = 0.4
	quad.material = mat
	_flash.mesh = quad
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)

func _build_off_hand() -> void:
	var holder := FpModel.new()
	_off_hand.add_child(holder)
	FpParts._glove(holder, holder, Vector3.ZERO, Vector3(10, 18, 0))
	_injector = Build.joint(_off_hand, "injector", Vector3(0.0, 0.05, -0.07), Vector3(60, 0, 0))
	Build.part(_injector, Build.tube(0.018, 0.018, 0.13), Build.paint("d9dcd6", 0.1, 0.4))
	Build.part(_injector, Build.tube(0.014, 0.014, 0.08), Build.paint("e39a3b", 0.0, 0.3, 2.0), Vector3(0, 0.01, 0.006))
	Build.part(_injector, Build.tube(0.001, 0.003, 0.05, 6), Build.paint("c0c4c8", 1.0, 0.2), Vector3(0, -0.09, 0))
	_flare = Build.joint(_off_hand, "flare", Vector3(0.0, 0.05, -0.05), Vector3(20, 0, 0))
	Build.part(_flare, Build.tube(0.018, 0.018, 0.2), Build.paint("a03224", 0.0, 0.6))
	_hook = Build.joint(_off_hand, "hook", Vector3(0.0, 0.05, -0.06))
	Build.part(_hook, Build.block(Vector3(0.07, 0.06, 0.18), 0.012), Build.paint("4a4f54", 0.9, 0.4))
	Build.part(_hook, Build.tube(0.0, 0.03, 0.08), Build.paint("b08a45", 1.0, 0.3), Vector3(0, 0, -0.13), Vector3(-90, 0, 0))
	holder._dress(_off_hand)
	_off_hand.hide()

func _model(id: StringName) -> FpModel:
	if not models.has(id):
		var m := FpModel.new()
		add_child(m)
		m.setup(id)
		m.hide()
		models[id] = m
	return models[id]

func show_weapon(id: StringName, time: float) -> void:
	_own = id
	_borrow = 0.0
	_present(id)
	# A real model has its own way of coming up.
	_lower = 0.0 if models[id].authored else 1.0
	_lower_to = 0.0
	_lower_rate = 1.0 / maxf(time, 0.05)
	_reload = 0.0
	models[id].play(&"equip", time)

func _present(id: StringName) -> void:
	shown = id
	_model(id)
	for key: StringName in models:
		models[key].visible = key == id

## Have every carried weapon loaded and drawn once.
func warm() -> void:
	for id: StringName in Game.loadout.weapons:
		if WeaponData.load_id(id).slot > 0:
			_model(id).show()
	await get_tree().process_frame
	await get_tree().process_frame
	for key: StringName in models:
		models[key].visible = key == shown

func lower() -> void:
	_lower_to = 1.0
	_lower_rate = 8.0

## Show another weapon for one quick action, then return to the held one.
func borrow(id: StringName, time: float) -> void:
	if shown and _model(shown).has_clip(&"melee"):
		_model(shown).play(&"melee", time, 1.25)
		_butting = true
		return
	_present(id)
	_borrow = time
	_lower = 0.35
	_lower_to = 0.0
	_lower_rate = 9.0

func play(clip: StringName, time: float) -> void:
	if shown:
		_model(shown).play(clip, time)
	if clip == &"reload":
		_reload = time

func play_empty() -> void:
	if shown and _model(shown).has_clip(&"fire_empty"):
		_model(shown).play(&"fire_empty", 0.3, 1.0)

func play_on(id: StringName, clip: StringName, time: float) -> void:
	if _butting:
		_butting = false
		return
	_model(id).play(clip, time, SWING_RATE if _model(id).authored else 0.0)
	if id == &"spanner":
		_swing = 0.0
		_swing_span = time
		_swing_side = -_swing_side

func stop() -> void:
	_reload = 0.0
	if shown:
		_model(shown).stop()

func gesture(clip: StringName, time: float) -> void:
	_gesture = clip
	_gesture_time = 0.0
	_gesture_span = time
	_injector.visible = clip == &"inject"
	_flare.visible = clip == &"throw"
	_hook.visible = clip == &"grapple"
	_off_hand.show()

func muzzle_position() -> Vector3:
	if shown and models.has(shown):
		var m: FpModel = models[shown]
		var at := m.muzzle.global_position
		if m.authored:
			# It is drawn with another field of view; find the point that looks the same in ours.
			var eye := player.view.camera
			var local := eye.global_transform.affine_inverse() * at
			var ratio := tan(deg_to_rad(eye.fov) * 0.5) / tan(deg_to_rad(FpModel.FOV) * 0.5)
			at = eye.global_transform * Vector3(local.x * ratio, local.y * ratio, local.z)
		return at
	return global_position

func fire(data: WeaponData) -> void:
	var m := _model(shown)
	m.play(&"fire", maxf(data.interval, 0.12), 1.0 if m.authored else 0.0)
	_kick_speed += Vector3(0, 0.35, 1.9) * (0.7 + data.recoil * 0.28) * (0.5 if m.authored else 1.0)
	_twist = randf_range(-1, 1) * data.recoil * 1.2
	_flash_time = 0.045
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.2) * (1.0 if data.pellets == 1 else 1.9)
	_flash.rotation.z = randf() * TAU
	_flash.visible = true

func _process(delta: float) -> void:
	if not player or not shown:
		return
	_borrow -= delta
	if _borrow <= 0.0 and _own and shown != _own:
		_present(_own)
		_lower = 0.5
	var m := _model(shown)
	m.animate(delta)
	var view := player.view
	var motor := player.motor
	var arsenal := player.arsenal
	var aim := ease(arsenal.aim_amount, -1.6)
	var steady := 1.0 - 0.82 * aim
	_lower = move_toward(_lower, _lower_to, delta * _lower_rate)
	_run = lerpf(_run, 1.0 if motor.sprinting and motor.on_ground and not arsenal.reloading() else 0.0, 1.0 - exp(-9.0 * delta))
	_sway = _sway.lerp((view.turned / maxf(delta, 0.001)).limit_length(7.0) * 0.011, 1.0 - exp(-9.0 * delta))
	var kick := Spring.settle(_kick, _kick_speed, 320.0, 26.0, delta)
	_kick = kick[0]
	_kick_speed = kick[1]
	_twist = lerpf(_twist, 0.0, 1.0 - exp(-11.0 * delta))
	var rest: Vector3 = REST.get(shown, Vector3(0.2, -0.2, -0.4))
	var aimed: Vector3 = AIMED.get(shown, rest)
	var base := Transform3D.IDENTITY
	if m.authored:
		# Real models are authored around the camera, already in place.
		rest = Vector3.ZERO
		aimed = Vector3.ZERO
		if SIGHTS.has(shown):
			if not _sighted.has(shown):
				var s: Array = SIGHTS[shown]
				_sighted[shown] = m.aligned(s[0], s[1], s[2])
			base = base.interpolate_with(_sighted[shown], aim)
		m.run(_run > 0.5)
	var at := rest.lerp(aimed, aim)
	var turn := Vector3.ZERO
	var breath := Time.get_ticks_msec() * 0.001
	at += Vector3(sin(breath * 0.9) * 0.0012, sin(breath * 1.7) * 0.0022, 0) * steady
	at += Vector3(view.bob.x * 0.55, -absf(view.bob.x) * 0.5 + view.bob.y * 0.4, 0) * steady * (1.0 + _run)
	at += Vector3(_sway.x, _sway.y, 0) * steady * 0.7
	turn += Vector3(-_sway.y * 130.0, _sway.x * 130.0, _sway.x * 190.0) * steady
	at += Vector3(0, clampf(-player.velocity.y * 0.006, -0.05, 0.05), 0) * steady
	at += Vector3(0, -0.28, 0.06) * ease(_lower, 1.8)
	turn += Vector3(-34, 12, 0) * ease(_lower, 1.8)
	if not m.has_clip(&"sprint"):
		at += Vector3(-0.05, -0.07, 0.05) * _run
		turn += Vector3(-16, 30, 10) * _run
	at += _kick * Vector3(0.02, 0.02, 0.055)
	turn += Vector3(_kick.z * 13.0, 0, _twist)
	if motor.mode == PlayerMotor.Mode.SLIDE:
		turn.z += 14.0
	elif motor.mode in [PlayerMotor.Mode.MANTLE, PlayerMotor.Mode.LADDER]:
		at.y -= 0.22
	if _reload > 0.0 and not m.authored:
		_reload -= delta
		var t := arsenal.reload_progress()
		var tip := FpParts._between(t, 0.0, 1.0, 0.16) if arsenal.reloading() else 0.0
		at += Vector3(-0.05, -0.02, 0.05) * tip
		turn += Vector3(14, 10, 26) * tip
	if _swing >= 0.0 and shown == &"spanner":
		_swing += delta
		_apply_swing(m, clampf(_swing / _swing_span, 0.0, 1.0))
		if _swing >= _swing_span:
			_swing = -1.0
			m.position = Vector3.ZERO
			m.rotation = Vector3.ZERO
	var tilt := Basis.from_euler(turn * (PI / 180.0))
	transform = Transform3D(tilt, at + WRIST - tilt * WRIST) * base if m.authored else Transform3D(tilt, at)
	_flash_time -= delta
	_flash.visible = _flash_time > 0.0 and shown != &"spanner"
	if _flash.visible:
		_flash.global_position = muzzle_position()
	_animate_gesture(delta)

func _apply_swing(m: FpModel, t: float) -> void:
	if m.authored:
		return
	# Back, through hard, and a lazy return.
	var back := FpParts._between(t, 0.0, 0.2, 0.1)
	var through := smoothstep(0.14, 0.3, t) * (1.0 - smoothstep(0.45, 1.0, t))
	var s := _swing_side
	m.position = Vector3(0.08 * s, 0.1, 0.1) * back + Vector3(-0.38 * s - 0.1, 0.02, -0.28) * through
	m.rotation_degrees = Vector3(30, -30 * s, -20 * s) * back + Vector3(-62, 48 * s, 40 * s) * through

func _animate_gesture(delta: float) -> void:
	if not _gesture:
		return
	_gesture_time += delta
	var t := _gesture_time / _gesture_span
	if t >= 1.0:
		_gesture = &""
		_off_hand.hide()
		return
	var up := FpParts._between(t, 0.0, 1.0, 0.25)
	# Off-hand space is the camera's, whatever the weapon is doing.
	var at := Vector3(-0.24, -0.5 + 0.3 * up, -0.38)
	var turn := Vector3.ZERO
	match _gesture:
		&"inject":
			var stab := FpParts._between(t, 0.3, 0.7, 0.1)
			at += Vector3(0.05, 0.02, 0.1) * stab
			turn = Vector3(-10, -40 * stab, 40 * stab)
		&"throw":
			var fling := smoothstep(0.25, 0.5, t)
			at += Vector3(0, 0.12, 0.12) * (1.0 - fling) * up + Vector3(0.1, 0.0, -0.3) * fling
			turn = Vector3(60 * (1.0 - fling) - 40 * fling, 0, 0)
			_flare.visible = t < 0.35
		&"grapple":
			at += Vector3(0, 0.05, -0.08) * up
	_off_hand.global_transform = player.view.camera.global_transform * Transform3D(Basis.from_euler(turn * (PI / 180.0)), at)
