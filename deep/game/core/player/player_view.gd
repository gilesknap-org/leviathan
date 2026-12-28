class_name PlayerView extends Node3D
# First-person camera: look input, bob, tilt, landing dip, recoil, shake, lamp. Runs per frame.

const PITCH_LIMIT := 1.5
## Metres to a wall at which the lamp starts to hold back.
const LAMP_NEAR := 4.5
## Radians a count at speed 1: 25 cm of desk for a full turn at 800 dpi, as most shooters start.
const MOUSE := 0.0008
const PAD_RATE := Vector2(2.7, 1.9)
## Held at the edge, the stick speeds up to this over a third of a second.
const PAD_WIND_UP := 1.9

var player: Player
var yaw := 0.0
var pitch := 0.0
var camera := Camera3D.new()
var lamp := SpotLight3D.new()
## The view model hangs here and inherits all camera motion.
var hands := Node3D.new()
var assist := AimAssist.new()
var lamp_on := true
## With the lamp out, this much of it is left: a low, wide light for a face close by. See MeasureDoor.
var lamp_low := 0.0
## The physics step in which the player was last set down somewhere.
var _set_down := -1
## Radians the player has turned this frame, for weapon sway.
var turned := Vector2.ZERO
var bob := Vector3.ZERO
## How many times larger than life things are shown.
var zoom := 1.0
## What a turn or an angle must be multiplied by to look the same on the screen as without the zoom.
var fov_scale: float:
	get: return 1.0 / zoom

var _recoil := Vector2.ZERO
var _recoil_hold := 0.0
var _trauma := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _tilt := 0.0
var _phase := 0.0
var _bob_weight := 0.0
var _clock := 0.0
var _mouse := Vector2.ZERO
var _pad_ramp := 0.0
var _narrow := 1.0
var _pulse := 0.0
var _death := 0.0
var _noise := FastNoiseLite.new()
# Running and dashing widen the view a little
var _wide := 1.0
var _fill := OmniLight3D.new()
# A turn the game makes for the player, added to theirs: how far, how long, how much of it is done
var _glide := Vector2.ZERO
var _glide_time := 0.0
var _glide_at := 1.0
# How much of the view is a climber's
var _climb := 0.0

func setup(owner_player: Player) -> void:
	player = owner_player
	top_level = true
	# Going top level keeps the turn of the start marker, which would be added to every look.
	global_basis = Basis.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.04
	camera.far = 600.0
	camera.cull_mask = 0xFFFFF
	add_child(camera)
	camera.make_current()
	camera.add_child(hands)
	lamp.position = Vector3(0.16, -0.14, -0.05)
	lamp.light_color = Color("ffe9c8")
	lamp.light_energy = 5.5
	lamp.spot_range = 26.0
	lamp.spot_angle = 27.0
	lamp.spot_angle_attenuation = 1.4
	lamp.spot_attenuation = 1.1
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.04
	lamp.light_volumetric_fog_energy = 0.35
	# The lamp sits beside the hands and would bleach them; they have their own soft light.
	lamp.light_cull_mask = 0xFFFFF & ~WeaponHands.LAYER
	camera.add_child(lamp)
	_fill.light_color = Color("ffe9c8")
	_fill.light_energy = 0.55
	_fill.omni_range = 2.5
	_fill.light_specular = 0.7
	_fill.light_cull_mask = WeaponHands.LAYER
	_fill.light_volumetric_fog_energy = 0.0
	_fill.position = Vector3(-0.35, 0.45, 0.25)
	camera.add_child(_fill)
	_noise.frequency = 0.9
	Fx.shaken.connect(add_trauma)
	player.motor.landed.connect(_on_landed)
	player.motor.stepped.connect(_on_step)

func forward() -> Vector3:
	return -camera.global_basis.z

func aim_origin() -> Vector3:
	return camera.global_position

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and player and player.controlled and not get_tree().paused:
		_mouse += (event as InputEventMouseMotion).screen_relative

func _process(delta: float) -> void:
	if not player:
		return
	_clock += delta
	var before := Vector2(yaw, pitch)
	_look(delta)
	_turn_for_them(delta)
	turned = Vector2(wrapf(yaw - before.x, -PI, PI), pitch - before.y)
	_place(delta)
	_light(delta)

func _look(delta: float) -> void:
	_zoom_in()
	if player.controlled and not player.arsenal.wheel_open:
		var look := by_mouse(_mouse) + assist.assist(player, by_stick(delta), delta)
		yaw += look.x
		pitch += look.y
	if not player.arsenal.wheel_open:
		_mouse = Vector2.ZERO
	pitch = clampf(pitch, -PITCH_LIMIT, PITCH_LIMIT)
	_recoil_hold -= delta
	if _recoil_hold <= 0.0:
		_recoil = _recoil.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta))

func _gain() -> float:
	return fov_scale * lerpf(1.0, Settings.num(&"aim_sensitivity"), player.arsenal.aim_amount)

## What so many counts of the mouse add to yaw and pitch.
func by_mouse(counts: Vector2) -> Vector2:
	var turn := counts * MOUSE * Settings.num(&"mouse_sensitivity") * _gain()
	return Vector2(-turn.x, turn.y if Settings.on(&"invert_y") else -turn.y)

## What the look stick, as it stands, adds to yaw and pitch in this frame.
func by_stick(delta: float) -> Vector2:
	var stick := Vector2(Input.get_action_raw_strength(&"look_right") - Input.get_action_raw_strength(&"look_left"),
		Input.get_action_raw_strength(&"look_down") - Input.get_action_raw_strength(&"look_up"))
	stick = shape_stick(stick, Settings.num(&"dead_zone"), Settings.num(&"outer_zone"), Settings.num(&"pad_curve"))
	# Slow enough to track with, fast enough to turn round: full deflection winds up.
	# A thumb that means to go sideways should not also climb.
	if absf(stick.y) < absf(stick.x) * 0.16:
		stick.y *= 0.35
	_pad_ramp = move_toward(_pad_ramp, 1.0 if stick.length() > 0.95 and player.arsenal.aim_amount < 0.3 else 0.0, delta * 3.0)
	var rate := PAD_RATE * Vector2(Settings.num(&"pad_sensitivity_x"), Settings.num(&"pad_sensitivity_y")) * _gain()
	return Vector2(-stick.x * rate.x * lerpf(1.0, PAD_WIND_UP, _pad_ramp), stick.y * rate.y * (1.0 if Settings.on(&"invert_y") else -1.0)) * delta

func _zoom_in() -> void:
	var arsenal := player.arsenal
	var amount := lerpf(arsenal.aim_was, arsenal.aim_amount, Engine.get_physics_interpolation_fraction())
	zoom = pow(arsenal.data.zoom if arsenal.data else 1.0, ease(amount, -1.6))

## The field of view, in degrees, that shows things so many times larger.
static func magnified(fov: float, times: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) / times))

## Turn to face this way over so many seconds. What the player does meanwhile counts as well.
func glide(yaw_: float, pitch_: float, time: float) -> void:
	_glide = Vector2(wrapf(yaw_ - yaw, -PI, PI), pitch_ - pitch)
	_glide_time = maxf(time, 0.01)
	_glide_at = 0.0

func _turn_for_them(delta: float) -> void:
	if _glide_at >= 1.0:
		return
	var was := smoothstep(0.0, 1.0, _glide_at)
	_glide_at = minf(_glide_at + delta / _glide_time, 1.0)
	var step := _glide * (smoothstep(0.0, 1.0, _glide_at) - was)
	yaw += step.x
	pitch = clampf(pitch + step.y, -PITCH_LIMIT, PITCH_LIMIT)

## The counts of the mouse that have not turned the view yet, for whoever takes the look over.
func take_counts() -> Vector2:
	var out := _mouse
	_mouse = Vector2.ZERO
	return out

## While the weapon wheel is open the look input steers it instead, and on a controller the walking stick as well:
## the thumb of the other one holds the button.
func take_wheel_input() -> Vector2:
	var out := _mouse * 0.012
	_mouse = Vector2.ZERO
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.3)
	if player.motor.choosing:
		var walk := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.3)
		stick = walk if walk.length() > stick.length() else stick
	return stick * 2.0 if stick.length() > 0.4 else out

## Radial dead zones and a response curve. Keeps direction, returns length 0..1.
static func shape_stick(raw: Vector2, inner: float, outer: float, curve: float) -> Vector2:
	var amount := raw.length()
	if amount <= inner:
		return Vector2.ZERO
	var scaled := clampf((amount - inner) / maxf(1.0 - inner - outer, 0.01), 0.0, 1.0)
	return raw / amount * pow(scaled, curve)

## Be where the player is now: the eye has already moved in this frame, and until the next physics step the smoothed
## place is still the old one. Otherwise the old place is seen once more.
func follow() -> void:
	_set_down = Engine.get_physics_frames()
	if player:
		_place(0.0)

func _place(delta: float) -> void:
	var calm := Settings.on(&"reduce_motion")
	var gain := 0.0 if calm else Settings.num(&"head_bob")
	var motor := player.motor
	var part := Engine.get_physics_interpolation_fraction()
	var feet := player.global_position if _set_down == Engine.get_physics_frames() else player.get_global_transform_interpolated().origin
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var walking := motor.on_ground and motor.mode == PlayerMotor.Mode.WALK
	_bob_weight = lerpf(_bob_weight, clampf(speed / 5.0, 0.0, 1.35) if walking else 0.0, 1.0 - exp(-9.0 * delta))
	var gap := 1.35 if motor.crouched else (2.25 if motor.sprinting else 1.75)
	_phase = fmod(_phase + speed * delta / gap * PI, TAU) if walking else _phase
	bob = Vector3(cos(_phase) * 0.028, -absf(sin(_phase)) * 0.042 + 0.02, 0) * _bob_weight
	var climbing := motor.climbing.on() and motor.climbing.part == Climbing.Part.HOLD
	_climb = lerpf(_climb, 1.0 if climbing else 0.0, 1.0 - exp(-7.0 * delta))
	# From hand to hand, one sway to two rungs.
	var swing := sin(motor.climbing.up / Ladder.GAP * PI) * _climb
	bob.x += swing * 0.03
	# Landing spring.
	var dip := Spring.settle(_dip, _dip_speed, 190.0, 21.0, delta)
	_dip = dip[0]
	_dip_speed = dip[1]
	var side := Vector2(player.velocity.x, player.velocity.z).dot(Vector2(cos(yaw), -sin(yaw)))
	var lean := -side * 0.0036
	if motor.mode == PlayerMotor.Mode.SLIDE:
		lean += 0.055
	elif motor.mode == PlayerMotor.Mode.MANTLE:
		lean += 0.04
	lean += swing * 0.012 * gain
	_tilt = lerpf(_tilt, 0.0 if calm else lean, 1.0 - exp(-10.0 * delta))
	_trauma = maxf(_trauma - delta * 1.7, 0.0)
	var shake := pow(_trauma, 2.0) * Settings.num(&"shake") * (0.25 if calm else 1.0)
	var t := _clock * 24.0
	var jitter := Vector3(_noise.get_noise_2d(t, 0) * 0.075, _noise.get_noise_2d(t, 50) * 0.075, _noise.get_noise_2d(t, 90) * 0.09) * shake
	global_position = feet + Vector3.UP * (lerpf(motor.eye_was, motor.eye, part) + _dip * (0.3 if calm else 1.0)) \
		+ Basis(Vector3.UP, yaw) * (bob * gain)
	var angles := Vector3(pitch + _recoil.y + jitter.x + _dip * 0.25, yaw + _recoil.x + jitter.y, _tilt + jitter.z + bob.x * 0.12 * gain)
	if not player.alive:
		_death = minf(_death + delta * 1.5, 1.0)
		var fall := ease(_death, 2.6)
		global_position.y = lerpf(global_position.y, feet.y + 0.24, fall)
		angles.z += fall * 1.25
		angles.x = lerpf(angles.x, 0.12, fall)
	camera.basis = Basis.from_euler(Vector3(clampf(angles.x, -1.56, 1.56), angles.y, angles.z))
	var wide := 1.0
	if not calm:
		wide += 0.055 * clampf((speed - 5.0) / 3.0, 0.0, 1.0) + (0.05 if motor.mode in [PlayerMotor.Mode.DASH, PlayerMotor.Mode.HOOK] else 0.0)
	_wide = lerpf(_wide, wide, 1.0 - exp(-16.0 * delta))
	camera.fov = magnified(Settings.vertical_fov() * _wide, zoom)

func _light(delta: float) -> void:
	_pulse = maxf(_pulse - delta * 0.7, 0.0)
	var energy := 5.5 * (1.0 if lamp_on else lamp_low)
	# On request the lamp breathes towards the objective; see Player.sense().
	energy += sin(_pulse * PI) * 3.0
	if player.health < 25.0 and lamp_on:
		energy *= 0.86 + 0.14 * _noise.get_noise_1d(_clock * 9.0)
	# Up against a pale wall the full beam burns out to white. The eye narrows.
	var ahead := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + forward() * LAMP_NEAR, Layers.WORLD)
	var wall := get_world_3d().direct_space_state.intersect_ray(ahead)
	var near := camera.global_position.distance_to(wall.position) / LAMP_NEAR if wall else 1.0
	_narrow = lerpf(_narrow, lerpf(0.22, 1.0, near), 1.0 - exp(-7.0 * delta))
	energy *= _narrow
	lamp.light_energy = lerpf(lamp.light_energy, energy, 1.0 - exp(-18.0 * delta))
	lamp.visible = lamp.light_energy > 0.05
	lamp.spot_angle = lerpf(lamp.spot_angle, 50.0 if lamp_low > 0.0 and not lamp_on else 27.0, 1.0 - exp(-18.0 * delta))
	_fill.light_energy = lerpf(_fill.light_energy, 0.55 if lamp_on else 0.16, 1.0 - exp(-8.0 * delta))
	lamp.basis = lamp.basis.slerp(Basis.from_euler(Vector3(_dip * 0.6 - turned.y * 1.4, -turned.x * 1.4, 0)), 1.0 - exp(-10.0 * delta))

func set_facing(yaw_: float, pitch_ := 0.0) -> void:
	yaw = yaw_
	pitch = pitch_
	_glide_at = 1.0
	_recoil = Vector2.ZERO

## Weapon kick in degrees: up and sideways. Recovers by itself.
func kick(up: float, side: float) -> void:
	_recoil += Vector2(deg_to_rad(side), deg_to_rad(up))
	_recoil.y = minf(_recoil.y, deg_to_rad(14.0))
	_recoil_hold = 0.06

func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)

func pulse() -> void:
	_pulse = 1.0

func toggle_lamp() -> void:
	lamp_on = not lamp_on
	Sfx.play(&"lamp_click")

func _on_landed(speed: float) -> void:
	_dip_speed -= clampf(speed * 0.14, 0.0, 1.7)

func _on_step(strength: float) -> void:
	_dip_speed -= 0.05 * strength

func reset() -> void:
	_death = 0.0
	_trauma = 0.0
	_recoil = Vector2.ZERO
