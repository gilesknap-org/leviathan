class_name Climbing extends RefCounted
# Ladders: getting on, up and down hand over hand, and off again. PlayerMotor.Mode.LADDER is all of it.
# The body is led along the ladder rather than pushed against it, so nothing on the way can catch it.

enum Part { ON, HOLD, OFF }

const PACE := 2.7
const FAST := 4.4
const SLIDE := 7.0
## The climb ends with the feet this far below the floor: the hands are on it by then.
const LOW := 0.95
## How far above the feet the hands reach for the rungs, and the feet for theirs.
const HANDS := 1.55
const FEET := -0.1

var motor: PlayerMotor
var ladder: Ladder
var part := Part.ON
## Metres from the foot of the ladder to the climber's feet, and metres a second along it.
var up := 0.0
var rate := 0.0
## 0 to 1 while getting on or off.
var through := 0.0
## Whether it began, or ends, at the head.
var at_head := false

var _path: Array[Vector3] = []
var _time := 0.5
var _corner := 0.5
var _at := Vector3.ZERO
var _wait := 0.0
# The stick as it was held when getting on: it means the way one was going until it is let go.
var _held := 0.0
var _steps := 0

func _init(of: PlayerMotor) -> void:
	motor = of

func on() -> bool:
	return motor.mode == PlayerMotor.Mode.LADDER and is_instance_valid(ladder)

# ---- getting on --------------------------------------------------------

func can_reach(l: Ladder) -> bool:
	return motor.mode != PlayerMotor.Mode.LADDER and _wait <= 0.0 and not _way_on(l).is_empty()

## From where the body stands to the rungs, in the ladder's own space. Empty when there is no way.
func _way_on(l: Ladder) -> Array[Vector3]:
	var none: Array[Vector3] = []
	var from := l.to_local(motor.body.global_position)
	var line := l.to_local(l.line(0.0))
	if Vector2(from.x - line.x, from.z - line.z).length() > Ladder.NEAR or from.y < -1.4 or from.y > l.size.y + 0.9:
		return none
	var top := _top(l)
	if l.floors() and from.y > top - 0.5:
		var over := Vector3(line.x, maxf(top, from.y), line.z)
		var down := Vector3(line.x, top - LOW - 0.1, line.z)
		# As high as an eye passes: a rail along the edge is stepped over.
		if l.open(from, over, true):
			return [from, over, down]
		for spot in l.floors():
			if l.open(from, spot, true) and l.open(spot, over, true):
				return [from, spot, over, down]
		return none
	var to := Vector3(line.x, clampf(from.y + 0.22, 0.12, maxf(top - LOW - 0.05, 0.12)), line.z)
	if l.open(from, to):
		return [from, to]
	# Beside it, against the wall: round its edge
	var out := Vector3(line.x, from.y, line.z + 0.5)
	if l.open(from, out) and l.open(out, to):
		return [from, out, to]
	return none

func get_on(l: Ladder) -> void:
	var way := _way_on(l)
	if way.is_empty():
		return
	ladder = l
	motor.ladder = l
	motor.settle()
	motor._enter(PlayerMotor.Mode.LADDER)
	at_head = way[0].y > way[-1].y + 0.4
	_held = 0.0
	if absf(motor.input_vector().y) > 0.2:
		_held = -1.0 if at_head else 1.0
	var turn := absf(wrapf(l.facing() - motor.body.view.yaw, -PI, PI))
	_follow(Part.ON, way, 0.5 + 0.13 * turn / PI + 0.12 * way[0].distance_to(way[1]) if at_head else clampf((way[0].distance_to(way[1]) + way[1].distance_to(way[-1])) / 3.2, 0.36, 0.55))
	motor.body.view.glide(l.facing(), -0.42 if at_head else 0.12, _time)
	Sfx.play(&"mantle", motor.body.global_position, -8.0)

func _follow(what: Part, way: Array[Vector3], time: float) -> void:
	part = what
	_path = way
	_time = time
	through = 0.0
	rate = 0.0
	_at = motor.body.global_position

# ---- every tick --------------------------------------------------------

func rest(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)

func tick(delta: float) -> void:
	# Somebody else moved the body: a checkpoint, a scene, the partner's hand up.
	if not is_instance_valid(ladder) or motor.body.global_position.distance_to(_at) > 0.1:
		_let_go(Vector3.ZERO)
		return
	motor.on_ground = false
	motor.crouched = false
	if part != Part.OFF and motor.pressed(&"jump"):
		motor.jumped.emit()
		_let_go(ladder.global_basis.z * 4.0 + Vector3.UP * 3.0)
		return
	if (part == Part.HOLD or part == Part.ON and through > 0.4) and motor.pressed(&"interact"):
		_let_go(Vector3.ZERO)
		return
	if part == Part.HOLD:
		_climb(delta)
	else:
		_go(delta)

func _go(delta: float) -> void:
	through = minf(through + delta / _time, 1.0)
	_put(_along(through), delta)
	if through < 1.0:
		return
	if part == Part.ON:
		part = Part.HOLD
		up = _path[-1].y
		_steps = _count()
		rate = 0.0
		return
	var feet := motor.body.global_position
	motor.crouched = not motor._fits(feet, PlayerMotor.STAND_HEIGHT)
	_wait = 0.25
	motor._enter(PlayerMotor.Mode.WALK)
	motor.body.velocity = motor._wish() * PlayerMotor.WALK

## Up or down first, then across, or the other way round; one runs into the other.
func _along(t: float) -> Vector3:
	if _path.size() == 2:
		return _path[0].lerp(_path[1], smoothstep(0.0, 1.0, t))
	if part == Part.ON and not at_head:
		var s := smoothstep(0.0, 1.0, t)
		return _path[0].lerp(_path[1], s).lerp(_path[1].lerp(_path[2], s), s)
	var legs := _path.size() - 1
	var a := _path[0]
	var b := _path[-1]
	if part == Part.OFF:
		var across := smoothstep(0.32, 1.0, t)
		return Vector3(lerpf(a.x, b.x, across), lerpf(a.y, b.y, smoothstep(0.0, 0.62, t)), lerpf(a.z, b.z, across))
	# On from the head: level along the floor, then down.
	var level := smoothstep(0.0, 0.68, t) * (legs - 1)
	var i := mini(int(level), legs - 2)
	var flat := _path[i].lerp(_path[i + 1], level - i)
	return Vector3(flat.x, lerpf(flat.y, b.y, smoothstep(0.42, 1.0, t)), flat.z)

func _put(at: Vector3, delta: float) -> void:
	var to := ladder.to_global(at)
	motor.body.velocity = (to - _at) / delta
	motor.body.global_position = to
	_at = to
	up = at.y

# ---- on the rungs ------------------------------------------------------

func _climb(delta: float) -> void:
	var stick := -motor.input_vector().y
	if absf(stick) < 0.2:
		_held = 0.0
		stick = 0.0
	elif _held != 0.0:
		stick = _held * absf(stick)
	var sliding := motor.sliding_down()
	var wish := stick * (FAST if motor._sprint_held else PACE)
	if sliding:
		wish = -SLIDE
	elif stick == 0.0:
		wish = _to_rung()
	rate = move_toward(rate, wish, (26.0 if absf(wish) > 0.01 else 40.0) * delta)
	var next := up + rate * delta
	var top := _top(ladder)
	if rate < 0.0:
		var ground := _ground(next)
		if ground > -INF or next < -0.05:
			_step_off(ground if ground > -INF else next, sliding)
			return
	elif rate > 0.0:
		if next > top - LOW:
			next = maxf(up, top - LOW)
			if stick > 0.0 and _climb_out(top):
				return
		if _roof(next) and not _roof(up):
			next = up
			rate = 0.0
	_put(ladder.to_local(ladder.line(next)), delta)
	var count := _count()
	if count != _steps:
		_steps = count
		if not sliding or count % 3 == 0:
			motor.stepped.emit(0.5)
			Settings.rumble(0.07, 0.0, 0.04)

## Half a rung gained each time a hand takes hold.
func _count() -> int:
	return floori((up + HANDS - Ladder.FIRST) / Ladder.GAP - Ladder.MOVING * 2.0)

## Nobody hangs with one hand in the air: finish the reach, or take it back.
func _to_rung() -> float:
	var at := fposmod((up + HANDS - Ladder.FIRST) / Ladder.GAP, 1.0)
	var rested := Ladder.MOVING * 2.0
	if at >= rested - 0.02:
		return 0.0
	return 1.1 if at > rested * 0.4 else -1.1

## How high above the ladder's foot the floor it leads to is.
func _top(l: Ladder) -> float:
	return l.floors()[0].y if l.floors() else l.size.y - 0.5

func _ground(at: float) -> float:
	var from := ladder.line(at) + Vector3.UP * 0.6
	var hit := motor.body.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.66, Layers.WORLD))
	return ladder.to_local(hit.position).y if hit else -INF

## A shut hatch, or whatever else hangs over the ladder.
func _roof(at: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.16
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = ladder.line(at) + Vector3.UP * (PlayerMotor.STAND_HEIGHT - 0.1)
	query.collision_mask = Layers.WORLD
	query.exclude = [motor.body.get_rid()]
	return not motor.body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

# ---- getting off -------------------------------------------------------

func _climb_out(top: float) -> bool:
	var line := ladder.to_local(ladder.line(0.0))
	# Beside whoever stands there; if they fill the place, against them, but as far from the other player as may be.
	for mask: int in [Layers.WORLD | Layers.ENEMY | Layers.PLAYER, Layers.WORLD]:
		var spots := ladder.floors()
		if mask == Layers.WORLD and Coop.players().size() > 1:
			spots = spots.duplicate()
			spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _apart(a) > _apart(b))
		for spot in spots:
			var feet := ladder.to_global(spot)
			if mask != Layers.WORLD and _apart(spot) < PlayerMotor.RADIUS * 2.0:
				continue
			if motor._fits(feet, PlayerMotor.CROUCH_HEIGHT, mask) and ladder.open(Vector3(line.x, maxf(top, spot.y), line.z), spot, true):
				at_head = true
				_follow(Part.OFF, [Vector3(line.x, up, line.z), Vector3(line.x, spot.y, line.z), spot], 0.5 + 0.12 * Vector2(spot.x - line.x, spot.z - line.z).length())
				var view := motor.body.view
				# Out beside or behind the ladder one turns to where one is going.
				var way := (ladder.global_basis * (spot - line)).slide(Vector3.UP)
				var yaw := view.yaw if way.normalized().dot(-ladder.global_basis.z) > 0.6 else atan2(-way.x, -way.z)
				view.glide(yaw, clampf(view.pitch, -0.3, 0.3), _time)
				Sfx.play(&"mantle", motor.body.global_position, -4.0)
				return true
	return false

## How far a place at the top is from the other player. Somebody just getting off there is as good as at the first place already.
func _apart(spot: Vector3) -> float:
	var least := INF
	for other in Coop.players():
		if other == motor.body:
			continue
		var at := ladder.to_local(other.global_position)
		if other.motor.mode == PlayerMotor.Mode.LADDER and at.y > _top(ladder) - LOW - 0.1 and Vector2(at.x, at.z).length() < Ladder.NEAR:
			at = ladder.floors()[0]
		least = minf(least, spot.distance_to(at))
	return least

func _step_off(ground: float, sliding: bool) -> void:
	at_head = false
	motor._crouch_held = false
	var line := ladder.to_local(ladder.line(0.0))
	if ground < up - 1.0:
		_let_go(Vector3.ZERO)
		return
	if sliding:
		motor.landed.emit(4.5)
	for back: float in [0.35, 0.2, 0.0]:
		var spot := Vector3(line.x, ground + 0.02, line.z + back)
		if back == 0.0 or motor._fits(ladder.to_global(spot), PlayerMotor.STAND_HEIGHT, Layers.WORLD | Layers.ENEMY | Layers.PLAYER):
			_follow(Part.OFF, [Vector3(line.x, up, line.z), spot], 0.22)
			return

func _let_go(speed: Vector3) -> void:
	_wait = 0.35
	motor._crouch_held = false
	motor._enter(PlayerMotor.Mode.WALK)
	motor.body.velocity = speed
