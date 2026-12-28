class_name PlayerMotor extends Node
# Movement: walk, sprint, crouch, slide, jump, dash, mantle, grapple pull, wading. Ladders are Climbing's.

signal stepped(strength: float)
signal jumped
signal landed(speed: float)
signal dashed
signal slid
## Was held between floor and roof, and ducks to get out.
signal caught

enum Mode { WALK, SLIDE, DASH, MANTLE, LADDER, HOOK }

const WALK := 4.6
const SPRINT := 7.2
const CROUCH := 2.3
const AIM := 3.1
## Walking backwards is slower, so you cannot simply back away from everything.
const BACK := 0.8
const ACCEL := 62.0
const BRAKE := 52.0
const AIR_ACCEL := 17.0
const GRAVITY := 20.0
const JUMP := 6.9
const COYOTE := 0.11
const BUFFER := 0.13
const STEP := 0.42
const DASH_SPEED := 14.5
const DASH_TIME := 0.17
const DASH_COOLDOWN := 1.5
const SLIDE_SPEED := 9.2
const SLIDE_TIME := 0.85
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.12
## Marlow is 1.98 m tall. The body stays shorter, so that every doorway still lets it by, and the
## eye comes down when there is less room than that above it.
const EYE := 1.85
const EYE_LOW := 1.64
const EYE_CROUCHED := 0.96
## Kept between the eye and whatever is overhead.
const CLEARANCE := 0.12
const PROBE := 0.14
const RADIUS := 0.34
const CAUGHT_TIME := 0.2
const DUCK_TIME := 0.5
const MANTLE_REACH := 0.75
const MANTLE_MAX := 2.15

var body: Player
var mode := Mode.WALK
var height := STAND_HEIGHT
var sprinting := false
var crouched := false
var on_ground := true
var dash_ready := 0.0
## The ladder last climbed.
var ladder: Ladder
var climbing := Climbing.new(self)
var water: Node3D
## Depth of water at the feet, 0..1 of body height.
var wading := 0.0
var hook := Vector3.ZERO
var stride := 0.0
## Eye height lags steps and crouching; both ends of the tick are kept for interpolation.
var eye := EYE
var eye_was := EYE

# Held between floor and roof: where, for how long, and below 0 how long one still stays down
var _caught_at := Vector3.INF
var _caught := 0.0
var _ducked := false
# Pushing on, and got nowhere last tick
var _snagged := false
var _step_debt := 0.0
var _duck := 0.0
var _coyote := 0.0
var _buffer := 0.0
var _mode_time := 0.0
var _dir := Vector3.FORWARD
var _push := Vector3.ZERO
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_time := 0.4
var _fall_speed := 0.0
var _sprint_held := false
var _shared := false
var _shared_run := false
var _crouch_held := false
var _hook_time := 0.0
## The walking stick chooses on the weapon wheel, or has not been let go since. One that was over already when the
## button went down walks on, until it has been in the middle or has turned.
var choosing := false
# Where it was when the button for the wheel went down
var _walked := Vector2.ZERO
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D

func setup(owner_body: Player) -> void:
	body = owner_body
	_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = RADIUS
	_shape.shape = _capsule
	body.add_child(_shape)
	body.floor_max_angle = deg_to_rad(47)
	body.floor_snap_length = STEP
	body.floor_constant_speed = true
	body.floor_block_on_wall = false
	body.safe_margin = 0.01
	_set_height(STAND_HEIGHT)

func input_vector() -> Vector2:
	return _stick() if body.controlled and not choosing else Vector2.ZERO

func _stick() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.18)

func pressed(action: StringName) -> bool:
	return body.controlled and Input.is_action_just_pressed(action) and not body.just_back()

func held(action: StringName) -> bool:
	return body.controlled and Input.is_action_pressed(action)

func tick(delta: float) -> void:
	_read_choosing()
	_mode_time += delta
	dash_ready = maxf(dash_ready - delta, 0.0)
	climbing.rest(delta)
	_buffer = BUFFER if pressed(&"jump") else maxf(_buffer - delta, 0.0)
	_push = _push.move_toward(Vector3.ZERO, 26.0 * delta)
	_read_stance()
	wading = _depth()
	match mode:
		Mode.WALK: _walk(delta)
		Mode.SLIDE: _slide(delta)
		Mode.DASH: _dash(delta)
		Mode.MANTLE: _mantle(delta)
		Mode.LADDER: climbing.tick(delta)
		Mode.HOOK: _pull(delta)
	_track_height(delta)

func _read_choosing() -> void:
	var stick := _stick()
	if not Controls.pad_active:
		choosing = false
	elif body.arsenal.wheel_open:
		choosing = choosing or stick == Vector2.ZERO or _walked == Vector2.ZERO or absf(stick.angle_to(_walked)) > PI * 0.25
	else:
		choosing = choosing and stick != Vector2.ZERO
		if not Input.is_action_pressed(&"weapon_wheel"):
			_walked = stick

# ---- stance ------------------------------------------------------------

func _read_stance() -> void:
	var stick := input_vector()
	_shared = Controls.pad_active and Controls.same_button(&"sprint", &"dash")
	if _shared:
		# Pushing forward it starts a run; any other way, or when already running, it is a dash.
		if pressed(&"sprint") and (on_ground or mode == Mode.LADDER) and not sprinting and stick.y < -0.5 and absf(stick.x) < 0.6 * -stick.y:
			_sprint_held = true
			_shared_run = true
		elif not pressed(&"sprint"):
			_shared_run = false
		if stick.length() < 0.3:
			_sprint_held = false
	elif Controls.pad_active or Settings.on(&"toggle_sprint"):
		if pressed(&"sprint"):
			_sprint_held = not _sprint_held
		if stick.length() < 0.3:
			_sprint_held = false
	else:
		_sprint_held = held(&"sprint")
	if Settings.on(&"toggle_crouch") or Controls.pad_active and Controls.pad_layout == Controls.HALO:
		if pressed(&"crouch"):
			_crouch_held = not _crouch_held
		if _sprint_held and pressed(&"sprint"):
			_crouch_held = false
	else:
		_crouch_held = held(&"crouch")
	sprinting = _sprint_held and stick.y < -0.25 and not crouched and body.arsenal.allows_sprint() and wading < 0.45

func _wants_dash() -> bool:
	return pressed(&"dash") and dash_ready <= 0.0 and not (_shared and _shared_run)

func _wish() -> Vector3:
	var stick := input_vector()
	return Basis(Vector3.UP, body.view.yaw) * Vector3(stick.x, 0, stick.y)

func _speed() -> float:
	var speed := WALK
	if crouched:
		speed = CROUCH
	elif sprinting:
		speed = SPRINT
	elif body.arsenal.aiming:
		speed = AIM
	if input_vector().y > 0.3:
		speed *= BACK
	return speed * (1.0 - 0.5 * clampf(wading * 1.3, 0.0, 1.0))

## Crouch on a ladder: let the rungs run through the hands.
func sliding_down() -> bool:
	return _crouch_held

## Hands and feet free for something else: not crouched, not about to jump.
func settle() -> void:
	_buffer = 0.0
	_crouch_held = false
	crouched = false

# ---- modes -------------------------------------------------------------

func _walk(delta: float) -> void:
	var v := body.velocity - _push
	var wish := _wish()
	var flat := Vector3(v.x, 0, v.z)
	on_ground = body.is_on_floor()
	_coyote = COYOTE if on_ground else maxf(_coyote - delta, 0.0)
	var target := wish * _speed()
	if on_ground:
		flat = flat.move_toward(target, (ACCEL if wish.length() > 0.05 else BRAKE) * delta)
	else:
		# Air control turns you but never brakes a good leap.
		if wish.length() > 0.05:
			var gain := target if target.length() > flat.length() else target.normalized() * flat.length()
			flat = flat.move_toward(gain, AIR_ACCEL * delta)
	_fall_speed = -v.y if not on_ground else _fall_speed
	v = Vector3(flat.x, v.y - GRAVITY * delta * (1.25 if v.y < 0.0 else 1.0), flat.z)
	if _buffer > 0.0 and _coyote > 0.0 and _can_rise():
		_jump(v)
		v = body.velocity
	elif _try_mantle(wish):
		return
	if _crouch_held and sprinting and on_ground and pressed(&"crouch"):
		_begin_slide(flat)
		return
	if _wants_dash():
		_begin_dash(wish)
		return
	crouched = _crouch_held or (crouched and not _can_rise())
	_move(v, delta, true)
	_mind_the_gap(wish, delta)

## Upright in a gap just as high as the body one is held fast, whichever way one pushes, and only ducking gets one out.
## So whoever pushes on there without moving at all ducks by themselves, and stays down until there is room again.
func _mind_the_gap(wish: Vector3, delta: float) -> void:
	if _ducked:
		_caught = minf(_caught + delta, 0.0)
		_ducked = crouched
		return
	var here := body.global_position
	if crouched or wish.length() < 0.3 or here.distance_to(_caught_at) > 0.06:
		_caught_at = here
		_caught = 0.0
	elif on_ground and wading < 0.45 and _under_a_roof():
		_caught += delta
		if _caught < CAUGHT_TIME:
			return
		_caught = 0.0
		if _held_fast():
			_caught = -DUCK_TIME
			_ducked = true
			crouched = true
			caught.emit()

## No way on, nor back: tried with the real step, for no sum tells it as surely. Where one can still step back it is only a wall,
## or a roof that comes down.
func _held_fast() -> bool:
	const TICKS := 4
	var here := body.global_transform
	var v := body.velocity
	var far := 0.0
	for k in 8:
		for i in TICKS:
			body.velocity = Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0) * 5.0
			body.move_and_slide()
		far = maxf(far, body.global_position.distance_to(here.origin))
		body.global_transform = here
		if far > 0.1:
			break
	# So that it knows again what it stands on
	body.velocity = Vector3.ZERO
	body.move_and_slide()
	body.global_transform = here
	body.velocity = v
	return far < 0.1

func _under_a_roof() -> bool:
	for i in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		if hit.get_normal().y < -0.5 and not hit.get_collider() is RigidBody3D and not hit.get_collider() is CharacterBody3D:
			return true
	return false

func _jump(v: Vector3) -> void:
	_buffer = 0.0
	_coyote = 0.0
	on_ground = false
	body.floor_snap_length = 0.0
	_crouch_held = false
	crouched = false
	body.velocity = Vector3(v.x, JUMP * (1.0 - 0.3 * wading), v.z)
	jumped.emit()

func _begin_slide(flat: Vector3) -> void:
	_enter(Mode.SLIDE)
	crouched = true
	_dir = flat.normalized()
	body.velocity = _dir * maxf(SLIDE_SPEED, flat.length())
	slid.emit()

func _slide(delta: float) -> void:
	on_ground = body.is_on_floor()
	var t := _mode_time / SLIDE_TIME
	var slope := body.get_floor_normal().dot(_dir) if on_ground else 0.0
	if slope > 0.12:
		_mode_time = minf(_mode_time, 0.3)
	var speed := lerpf(SLIDE_SPEED, CROUCH, ease(t, 1.9))
	_dir = _dir.slerp((_dir + _wish() * 0.6).normalized(), 2.0 * delta).normalized()
	if _buffer > 0.0 and on_ground and _can_rise():
		_enter(Mode.WALK)
		_jump(_dir * minf(speed + 0.6, SLIDE_SPEED))
		return
	if _wants_dash():
		_begin_dash(_wish())
		return
	if t >= 1.0 or not _crouch_held or Vector3(body.velocity.x, 0, body.velocity.z).length() < 1.5 and _mode_time > 0.1:
		_enter(Mode.WALK)
		_sprint_held = _sprint_held and not _crouch_held
	_move(Vector3(_dir.x * speed, body.velocity.y - GRAVITY * delta, _dir.z * speed), delta, true)

func _begin_dash(wish: Vector3) -> void:
	_enter(Mode.DASH)
	_dir = wish.normalized() if wish.length() > 0.2 else -Basis(Vector3.UP, body.view.yaw).z
	dash_ready = DASH_COOLDOWN
	dashed.emit()

func _dash(delta: float) -> void:
	on_ground = body.is_on_floor()
	var t := _mode_time / DASH_TIME
	_move(_dir * lerpf(DASH_SPEED, SPRINT, t * t), delta, on_ground)
	if _mode_time >= DASH_TIME:
		_enter(Mode.WALK)
		body.velocity = _dir * (SPRINT if on_ground else SPRINT * 0.9)

## Begin a grapple pull. Ends at the point, on jump, or after a few seconds.
func start_hook(point: Vector3) -> void:
	hook = point
	_hook_time = 0.0
	_enter(Mode.HOOK)

func stop_hook() -> void:
	if mode == Mode.HOOK:
		_enter(Mode.WALK)

func _pull(delta: float) -> void:
	on_ground = false
	_hook_time += delta
	var centre := body.global_position + Vector3.UP * 1.1
	var to := hook - centre
	var pull := to.normalized() * body.arsenal.winch_speed()
	var v := body.velocity.lerp(pull, 1.0 - exp(-6.0 * delta)) + _wish() * 9.0 * delta
	v.y -= 3.0 * delta
	if to.length() < 1.6 or _hook_time > 3.5:
		_enter(Mode.WALK)
		v = Vector3(v.x * 0.55, maxf(v.y * 0.4, 5.2), v.z * 0.55)
	elif _buffer > 0.0 and _hook_time > 0.12:
		_buffer = 0.0
		_enter(Mode.WALK)
		v += Vector3.UP * 3.0
	elif _hook_time > 0.4 and body.get_real_velocity().length() < 1.0:
		_enter(Mode.WALK)
	_move(v, delta, false)

# ---- mantle ------------------------------------------------------------

func _try_mantle(wish: Vector3) -> bool:
	var pushing := wish.dot(-Basis(Vector3.UP, body.view.yaw).z) > 0.3
	if not pushing or not (held(&"jump") or _buffer > 0.0):
		return false
	if on_ground and _buffer <= 0.0:
		return false
	var ledge := _find_ledge(wish.normalized())
	if ledge == Vector3.INF:
		return false
	_enter(Mode.MANTLE)
	_buffer = 0.0
	_mantle_from = body.global_position
	_mantle_to = ledge
	_mantle_time = remap(clampf(ledge.y - _mantle_from.y, 0.4, MANTLE_MAX), 0.4, MANTLE_MAX, 0.2, 0.48)
	Sfx.play(&"mantle", body.global_position)
	return true

func _find_ledge(dir: Vector3) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var feet := body.global_position
	var wall := {}
	for y: float in [0.55, 1.1, 1.6]:
		var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * y, feet + Vector3.UP * y + dir * (RADIUS + MANTLE_REACH), Layers.WORLD)
		wall = space.intersect_ray(ray)
		if wall:
			break
	if not wall or absf((wall.normal as Vector3).y) > 0.35:
		return Vector3.INF
	var over: Vector3 = wall.position + dir * 0.28
	var top := Vector3(over.x, feet.y + MANTLE_MAX + 0.1, over.z)
	var down := PhysicsRayQueryParameters3D.create(top, Vector3(over.x, feet.y + 0.45, over.z), Layers.WORLD)
	var floor_hit := space.intersect_ray(down)
	if not floor_hit or (floor_hit.normal as Vector3).y < 0.7:
		return Vector3.INF
	var ledge: Vector3 = floor_hit.position + Vector3.UP * 0.02
	# A ceiling in between: that is the roof, not a ledge. One ray at the chest: a wider check would refuse climbs past a lip.
	var above := Vector3(feet.x, ledge.y + CROUCH_HEIGHT * 0.5, feet.z)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP, above, Layers.WORLD)):
		return Vector3.INF
	# And a thin wall in between: that is the next room's floor, or nothing at all
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(above, ledge + Vector3.UP * CROUCH_HEIGHT * 0.5, Layers.WORLD)):
		return Vector3.INF
	return ledge if _fits(ledge, CROUCH_HEIGHT) and _fits(Vector3(feet.x, ledge.y, feet.z), CROUCH_HEIGHT) else Vector3.INF

func _mantle(_delta: float) -> void:
	on_ground = false
	var t := clampf(_mode_time / _mantle_time, 0.0, 1.0)
	var up := ease(clampf(t * 1.5, 0.0, 1.0), 0.6)
	var over := ease(clampf(t * 1.7 - 0.7, 0.0, 1.0), -1.4)
	body.global_position = Vector3(lerpf(_mantle_from.x, _mantle_to.x, over), lerpf(_mantle_from.y, _mantle_to.y, up), lerpf(_mantle_from.z, _mantle_to.z, over))
	body.velocity = Vector3.ZERO
	if t >= 1.0:
		crouched = not _fits(_mantle_to, STAND_HEIGHT)
		_enter(Mode.WALK)
		body.velocity = _wish() * WALK

# ---- shared ------------------------------------------------------------

func _enter(next: Mode) -> void:
	mode = next
	_mode_time = 0.0
	if next != Mode.WALK:
		_push = Vector3.ZERO

func _move(v: Vector3, delta: float, grounded_rules: bool) -> void:
	var before := body.global_position
	var was_ground := body.is_on_floor()
	var rising := v.y > 0.5
	body.floor_snap_length = STEP if grounded_rules and not rising else 0.0
	body.velocity = v + _push
	if grounded_rules and was_ground and not rising:
		_step_debt += StepMove.climb(body, Vector3(body.velocity.x, 0, body.velocity.z) * delta, STEP, _snagged)
	var wished := Vector2(body.velocity.x, body.velocity.z).length() * delta
	body.move_and_slide()
	_shove_debris()
	on_ground = body.is_on_floor()
	var moved := body.global_position - before
	_snagged = wished > 0.01 and Vector2(moved.x, moved.z).length() < wished * 0.1
	if on_ground and was_ground and moved.y < -0.05 and body.get_floor_normal().y > 0.97:
		_step_debt += moved.y
	if on_ground and not was_ground and grounded_rules:
		landed.emit(maxf(_fall_speed, 0.0))
		_fall_speed = 0.0
	if on_ground and mode == Mode.WALK:
		stride += Vector2(moved.x, moved.z).length()
		var gap := 1.35 if crouched else (2.25 if sprinting else 1.75)
		if stride > gap:
			stride -= gap
			stepped.emit(0.35 if crouched else (1.0 if sprinting else 0.65))

func _shove_debris() -> void:
	for i in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		var other := hit.get_collider() as RigidBody3D
		if other:
			other.apply_impulse(-hit.get_normal() * minf(body.velocity.length(), 5.0) * 0.6, hit.get_position() - other.global_position)

func push(impulse: Vector3) -> void:
	if mode in [Mode.MANTLE, Mode.LADDER]:
		return
	_push += Vector3(impulse.x, 0, impulse.z)
	if impulse.y > 1.0:
		body.floor_snap_length = 0.0
		body.velocity.y = maxf(body.velocity.y, impulse.y)

## Steady wind, metres per second squared. Lifts too, if it blows up hard enough.
func blow(force: Vector3, delta: float) -> void:
	if mode in [Mode.MANTLE, Mode.LADDER]:
		return
	body.velocity += force * delta * (1.0 if on_ground and force.y < GRAVITY else 1.6)
	if force.y > GRAVITY:
		body.floor_snap_length = 0.0

func _depth() -> float:
	if not is_instance_valid(water):
		return 0.0
	return clampf((water.surface_y() - body.global_position.y) / STAND_HEIGHT, 0.0, 1.0)

func _track_height(delta: float) -> void:
	var target := CROUCH_HEIGHT if crouched else STAND_HEIGHT
	height = move_toward(height, target, 6.5 * delta)
	_set_height(height)
	_step_debt = clampf(_step_debt * exp(-14.0 * delta), -0.5, 0.5)
	eye_was = eye
	var upright := remap(height, CROUCH_HEIGHT, STAND_HEIGHT, EYE_CROUCHED, EYE)
	var room := _headroom(Vector3.ZERO)
	# Begin to duck a little before the beam, not under it.
	var ahead := _headroom(Vector3(body.velocity.x, 0, body.velocity.z).limit_length(6.0) * 0.14)
	_duck = lerpf(_duck, clampf(upright - minf(room, ahead), 0.0, EYE - EYE_LOW), 1.0 - exp(-14.0 * delta))
	eye = minf(upright - _duck - _step_debt, maxf(room, minf(upright, EYE_LOW)))

## How high above the feet the eye may be, `off` to one side of the body.
func _headroom(off: Vector3) -> float:
	var space := body.get_world_3d().direct_space_state
	var low := height - RADIUS
	var from := body.global_position + Vector3.UP * low
	if off:
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + off * 1.3, Layers.WORLD))
		if wall:
			off = off.limit_length(maxf(from.distance_to(wall.position) - PROBE * 1.5, 0.0))
	var ball := SphereShape3D.new()
	ball.radius = PROBE
	var up := PhysicsShapeQueryParameters3D.new()
	up.shape = ball
	up.transform.origin = from + off
	up.collision_mask = Layers.WORLD
	up.exclude = [body.get_rid()]
	up.motion = Vector3.UP * (EYE + CLEARANCE - PROBE - low)
	return low + up.motion.y * space.cast_motion(up)[0] + PROBE - CLEARANCE

func _set_height(value: float) -> void:
	height = value
	_capsule.height = value
	_shape.position.y = value * 0.5

func _can_rise() -> bool:
	if _ducked:
		return _caught >= 0.0 and _fits(body.global_position + Vector3.UP * 0.03, STAND_HEIGHT + 0.1)
	return height > STAND_HEIGHT - 0.02 or _fits(body.global_position + Vector3.UP * 0.03, STAND_HEIGHT)

func _fits(feet: Vector3, tall: float, mask := Layers.WORLD) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS - 0.03
	shape.height = tall - 0.06
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (tall * 0.5 + 0.02))
	query.collision_mask = mask
	query.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
