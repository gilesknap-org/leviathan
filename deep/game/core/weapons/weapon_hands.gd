class_name WeaponHands extends Node3D
# Holds the first-person models and gives them weight: sway, bob, recoil, sprint, aim, equip.

## Visual layer of everything held, so the lamp can skip it.
const LAYER := 1 << 1

## Rear sight, front sight (x right, y forward, z up on the weapon) and distance from the eye.
const SIGHTS := {
	&"breacher": [Vector3(0, -0.03, 0.106), Vector3(0, 0.375, 0.0925), 0.27],
	&"arc_lance": [Vector3(0, -0.05, 0.142), Vector3(0, 0.4, 0.12), 0.3],
}
## Magnified, sights and gauge would stand in front of what is shot at. This one is held low instead, and the
## crosshair draws a ring. Metres, and degrees.
const HELD_LOW := {&"rivet_gun": [Vector3(0.055, -0.115, 0.03), Vector3(3, 0, 0)]}
## The hand with something in it, and how fast its clip is played.
const GESTURES := {&"injector": 1.6, &"flare": 1.8, &"grapple": 1.0}
## Brings the drawn swing's contact to Spanner.CONTACT.
const SWING_RATE := 1.35
## What everything turns about when it sways: roughly the wrist.
const WRIST := Vector3(0.18, -0.2, -0.35)

var player: Player
var models := {}
var shown := &""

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
var _sighted := {}
var _flash := MeshInstance3D.new()
var _flash_time := 0.0
# 1 while both hands are on a ladder
var _away := 0.0
var _climbing := ClimbingHands.new()

func setup(owner_player: Player) -> void:
	player = owner_player
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.25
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
	player.view.add_child(_climbing)
	_climbing.setup(player)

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
	_lower = 0.0
	_lower_to = 0.0
	_lower_rate = 1.0 / maxf(time, 0.05)
	models[id].play(&"equip", time)

func _present(id: StringName) -> void:
	shown = id
	_model(id)
	for key: StringName in models:
		models[key].visible = key == id

## Have every carried weapon loaded and drawn once, and those that lie about in the level: reading one takes over half a second.
func warm() -> void:
	var ids: Array = Game.loadout.weapons + GESTURES.keys()
	for p: Node in Game.level.find_children("*", "Pickup", true, false) if Game.level else ([] as Array[Node]):
		if (p as Pickup).kind == "weapon":
			ids.append((p as Pickup).item)
	for id: StringName in ids:
		_model(id).show()
	_climbing.warming = true
	await get_tree().process_frame
	await get_tree().process_frame
	_climbing.warming = false
	for key: StringName in models:
		models[key].visible = key == shown

func lower() -> void:
	_lower_to = 1.0
	_lower_rate = 8.0

## Show another weapon for one quick action, then return to the held one.
func borrow(id: StringName, time: float) -> void:
	if id == &"spanner" and shown and _model(shown).has_clip(&"melee"):
		_model(shown).play(&"melee", time, 1.25)
		_butting = true
		return
	_present(id)
	_borrow = time
	_lower = 0.35
	_lower_to = 0.0
	_lower_rate = 9.0

func play(clip: StringName, time: float) -> void:
	if _own:
		_take_back()
		_model(_own).play(clip, time)

func play_empty() -> void:
	if shown and _model(shown).has_clip(&"fire_empty"):
		_model(shown).play(&"fire_empty", 0.3, 1.0)

func play_on(id: StringName, clip: StringName, time: float) -> void:
	if _butting:
		_butting = false
		return
	_model(id).play(clip, time, SWING_RATE)

func stop() -> void:
	if _own:
		_model(_own).stop()

## Keep a looping clip going until stop().
func hold(clip: StringName) -> void:
	if _own:
		_take_back()
		_model(_own).hold(clip)

func _take_back() -> void:
	if shown != _own:
		_borrow = 0.0
		_present(_own)

## Put the weapon aside for a quick job with the hands or the grapple. Returns how long it takes.
func gesture(id: StringName) -> float:
	var rate: float = GESTURES[id]
	var time := _model(id).length(&"fire") / rate
	borrow(id, maxf(time, 0.9) if id == &"grapple" else time)
	_model(id).play(&"fire", time, rate)
	return time

func muzzle_position() -> Vector3:
	if shown and models.has(shown):
		var m: FpModel = models[shown]
		# It is drawn with another field of view; find the point that looks the same in ours.
		var eye := player.view.camera
		var local := eye.global_transform.affine_inverse() * m.muzzle.global_position
		var ratio := tan(deg_to_rad(eye.fov) * 0.5) / tan(deg_to_rad(FpModel.FOV) * 0.5)
		return eye.global_transform * Vector3(local.x * ratio, local.y * ratio, local.z)
	return global_position

func fire(data: WeaponData) -> void:
	_take_back()
	var m := _model(shown)
	m.play(&"fire", maxf(data.interval, 0.12), 1.0)
	_kick_speed += Vector3(0, 0.35, 1.9) * (0.7 + data.recoil * 0.28) * 0.5
	_twist = randf_range(-1, 1) * data.recoil * 1.2
	_flash_time = 0.045
	_flash.scale = Vector3.ONE * randf_range(0.8, 1.2) * (1.0 if data.pellets == 1 else 1.9)
	if HELD_LOW.has(shown):
		_flash.scale *= 1.0 - 0.5 * player.arsenal.aim_amount
	_flash.rotation.z = randf() * TAU
	_flash.visible = true

func _process(delta: float) -> void:
	if not player or not shown:
		return
	_borrow -= delta
	if _borrow <= 0.0 and shown != _own:
		if not _own:
			_model(shown).hide()
			shown = &""
			return
		_present(_own)
		_lower = 0.5
	var m := _model(shown)
	var view := player.view
	var motor := player.motor
	var arsenal := player.arsenal
	var aim := ease(arsenal.aim_amount, -1.6)
	var steady := 1.0 - 0.82 * aim
	_lower = move_toward(_lower, _lower_to, delta * _lower_rate)
	_away = move_toward(_away, 1.0 if motor.climbing.on() else 0.0, delta * 6.0)
	_run = lerpf(_run, 1.0 if motor.sprinting and motor.on_ground and not arsenal.reloading() else 0.0, 1.0 - exp(-9.0 * delta))
	_sway = _sway.lerp((view.turned / maxf(delta, 0.001)).limit_length(7.0) * 0.011, 1.0 - exp(-9.0 * delta))
	var kick := Spring.settle(_kick, _kick_speed, 320.0, 26.0, delta)
	_kick = kick[0]
	_kick_speed = kick[1]
	_twist = lerpf(_twist, 0.0, 1.0 - exp(-11.0 * delta))
	# The models are drawn around the camera, already in place; aiming brings the sights to the eye.
	var base := Transform3D.IDENTITY
	if SIGHTS.has(shown):
		if not _sighted.has(shown):
			var s: Array = SIGHTS[shown]
			_sighted[shown] = m.aligned(s[0], s[1], s[2])
		base = base.interpolate_with(_sighted[shown], aim)
	m.run(_run > 0.5)
	var at := Vector3.ZERO
	var turn := Vector3.ZERO
	if HELD_LOW.has(shown):
		at += HELD_LOW[shown][0] * aim
		turn += HELD_LOW[shown][1] * aim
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
	elif motor.mode == PlayerMotor.Mode.MANTLE:
		at.y -= 0.22
	at += Vector3(0.05, -0.6, -0.05) * ease(_away, -1.8)
	turn += Vector3(-14, 10, 0) * ease(_away, -1.8)
	var tilt := Basis.from_euler(turn * (PI / 180.0))
	transform = Transform3D(tilt, at + WRIST - tilt * WRIST) * base
	_flash_time -= delta
	_flash.visible = _flash_time > 0.0 and shown != &"spanner"
	if _flash.visible:
		_flash.global_position = muzzle_position()
