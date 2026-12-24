class_name AimAssist extends RefCounted
# Controller aim help on the model of the Halo games. Each weapon has two cones around the
# reticle, measured to the edge of the target's body and not to its middle:
#   magnetism (wide)  the look slows down (friction) and is carried along with the target
#                     while a stick is being used (adhesion); it never pulls on its own
#   autoaim (narrow)  the shot is turned on to the nearest part of the body, and the reticle
#                     goes red because pulling the trigger now will hit
# The maths is static so that it can be tested. Strength 0, or a mouse, switches the help off;
# the red reticle stays, as it only tells the truth.

## How much of the look speed is lost on target, and how much of its movement is followed.
const FRICTION := 0.5
const ADHESION := 0.62
## A head or weak point draws the shot within this share of the autoaim cone.
const SOFT_SHARE := 0.45
## Help fades out over the last part of a weapon's range.
const FADE := 0.25

var target: Enemy
## True when a shot fired now would hit something hostile.
var on_target := false
var _last := Vector2.INF
var _scan := 0.0

static func active_strength() -> float:
	return Settings.num(&"aim_assist") if Controls.pad_active else 0.0

# ---- the maths ---------------------------------------------------------

## How far inside the magnetism cone: 0 at its edge, 1 from the autoaim cone inwards.
static func weight(error: float, narrow: float, wide: float) -> float:
	return 1.0 - smoothstep(narrow, maxf(wide, narrow + 0.01), error)

## Look-speed multiplier at that weight.
static func friction(at: float, strength: float) -> float:
	return 1.0 - FRICTION * at * strength

## The point of a body (a line from `a` to `b`, `radius` thick) nearest to the line of aim, and
## how many degrees the aim misses it by: 0 when the aim passes through.
static func nearest(origin: Vector3, aim: Vector3, a: Vector3, b: Vector3, radius: float) -> Dictionary:
	var ends := Geometry3D.get_closest_points_between_segments(origin, origin + aim * 200.0, a, b)
	var on_line := ends[0]
	var core := ends[1]
	var to := core - origin
	var gap := maxf(to.length(), 0.01)
	var miss := rad_to_deg(aim.angle_to(to))
	var size := rad_to_deg(asin(clampf(radius / gap, 0.0, 1.0)))
	# A little inside the outline, or the bent shot would only graze it.
	var out := on_line - core
	return {error = maxf(miss - size, 0.0), point = core + out.limit_length(radius * 0.7), distance = gap}

## Turn `aim` on to `point` if that is a turn of no more than `most` degrees.
static func bend(origin: Vector3, aim: Vector3, point: Vector3, most: float) -> Vector3:
	var to := (point - origin).normalized()
	return to if rad_to_deg(aim.angle_to(to)) <= most else aim

static func fade(distance: float, reach: float) -> float:
	return clampf((reach - distance) / (reach * FADE), 0.0, 1.0)

# ---- every frame -------------------------------------------------------

## Adjust this frame's stick look (radians: yaw, pitch).
func assist(player: Player, look: Vector2, delta: float) -> Vector2:
	var data := player.arsenal.data
	if not data:
		target = null
		on_target = false
		return look
	var eye := player.view.camera.global_position
	var aim := player.view.forward()
	# Zoomed in, the same help covers the same part of the screen.
	var zoom := player.view.fov_scale
	_scan -= delta
	if _scan <= 0.0 or not _usable(target):
		_scan = 0.05
		var found := _pick(player, eye, aim, data)
		if found != target:
			target = found
			_last = Vector2.INF
	var strength := active_strength()
	if not target:
		on_target = false
		return look
	var body := _body(target, eye, aim)
	on_target = body.error <= data.autoaim * zoom * strength and body.distance < data.assist_range
	if strength <= 0.0:
		return look
	var at := weight(body.error, data.autoaim * zoom, data.magnetism * zoom) * fade(body.distance, data.assist_range)
	var to := target.aim_point() - eye
	var angles := Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	var busy := look != Vector2.ZERO or player.motor.input_vector().length() > 0.2
	look *= friction(at, strength)
	if _last != Vector2.INF and busy:
		var follow := Vector2(wrapf(angles.x - _last.x, -PI, PI), angles.y - _last.y)
		# Anything faster is passing right by, and would spin the view.
		if follow.length() < 3.0 * delta:
			look += follow * ADHESION * at * strength
	_last = angles
	return look

## The direction a shot leaves in.
static func shot(player: Player, eye: Vector3, aim: Vector3, data: WeaponData) -> Vector3:
	var strength := active_strength()
	var most := data.autoaim * player.view.fov_scale * strength
	if most <= 0.0:
		return aim
	var best := aim
	var least := most
	for e: Enemy in player.get_tree().get_nodes_in_group(&"enemy"):
		if not _fair(e) or not _clear(player, eye, e.aim_point()):
			continue
		var body := _body(e, eye, aim)
		if body.distance > data.assist_range or body.error > least:
			continue
		least = body.error
		best = bend(eye, aim, body.point, most * 2.0) if body.error > 0.0 else aim
		for part: StringName in [&"weak", &"head"]:
			var spot := e.model.part_node(part)
			if not spot:
				continue
			var off := rad_to_deg(aim.angle_to(spot.global_position - eye))
			if off <= most * SOFT_SHARE + rad_to_deg(atan2(0.12, body.distance)) and _clear(player, eye, spot.global_position):
				best = (spot.global_position - eye).normalized()
				break
	return best

static func _body(e: Enemy, eye: Vector3, aim: Vector3) -> Dictionary:
	var up := e.global_basis.y.normalized()
	var r := e.aim_radius()
	var top := maxf(e.body_height - r, r)
	return nearest(eye, aim, e.global_position + up * minf(r, top), e.global_position + up * top, r)

static func _fair(e: Enemy) -> bool:
	return e.targetable() and e.hostile_to_player()

func _usable(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and _fair(node)

func _pick(player: Player, eye: Vector3, aim: Vector3, data: WeaponData) -> Enemy:
	var best: Enemy
	var least := data.magnetism * player.view.fov_scale
	for e: Enemy in player.get_tree().get_nodes_in_group(&"enemy"):
		if not _fair(e):
			continue
		var body := _body(e, eye, aim)
		if body.distance > data.assist_range:
			continue
		# Stay with the one already followed unless another is clearly nearer the reticle.
		var error: float = body.error - (1.0 if e == target else 0.0)
		if error < least and _clear(player, eye, e.aim_point()):
			least = error
			best = e
	return best

static func _clear(player: Player, from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
