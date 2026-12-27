class_name EngineEscape extends Node3D
# She breathes in and everything lifts. Behind the player the sea comes up: she is going to dive.
# The water keeps a timetable, but it waits a little for anyone who is moving and hurries nobody who is not in its way.
# With two it waits for the lower one. The host has the clock and the water; each machine blows its own player along.

signal out

## Seconds since the start, height of the water.
const TIMES: Array[float] = [0.0, 12.0, 30.0, 55.0, 80.0, 110.0, 140.0, 165.0, 185.0, 205.0]
const LEVELS: Array[float] = [-6.0, 6.0, 38.0, 47.0, 56.0, 78.0, 98.0, 112.0, 130.0, 160.0]
## Seconds behind the timetable before the water stops waiting.
const MERCY := 18.0
## The same, down at the wound: the first draught has still to be found.
const FIRST_MERCY := 50.0

## The way out as x, y, z, x, y, z...
@export var way: Array = []

var running := false
var clock := 0.0
var sea := -6.0
var _player: Player
var _path := PackedVector3Array()
var _water: MeshInstance3D
var _bits: GPUParticles3D
var _roar: Node
## Player -> seconds under it.
var _wet := {}
var _told := 0.0

func _ready() -> void:
	for i in range(0, way.size() - 2, 3):
		_path.append(Vector3(way[i], way[i + 1], way[i + 2]))
	_water = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(150, 150)
	plane.subdivide_width = 40
	plane.subdivide_depth = 40
	_water.mesh = plane
	_water.material_override = load("res://world/materials/water.tres")
	_water.hide()
	add_child(_water)

func begin(player: Player, at_clock := 0.0) -> void:
	if running:
		return
	_player = player
	running = true
	clock = at_clock
	sea = _height(clock)
	_water.show()
	_bits = EngineAir.lifting()
	add_child(_bits)
	_roar = EngineSound.play("flood", self, null, -30.0, 14.0, true)

## Host: whoever is lowest of those on their feet.
func _lowest() -> Player:
	var low := _player
	for p in Coop.players():
		if p.alive and (not low.alive or p.global_position.y < low.global_position.y):
			low = p
	return low

func coop_told(_what: StringName, value: Variant) -> void:
	if Coop.guest and value is Array and value.size() == 2 and value[0] is float and value[1] is float and is_finite(value[0]) and is_finite(value[1]):
		clock = value[0]
		sea = value[1] if absf(value[1] - sea) > 6.0 else lerpf(sea, value[1], 0.5)

func stop() -> void:
	running = false
	_water.hide()
	if _bits:
		_bits.emitting = false
	if is_instance_valid(_roar):
		create_tween().tween_property(_roar, "volume_db", -60.0, 3.0)
	out.emit()

static func _height(t: float) -> float:
	for i in range(1, TIMES.size()):
		if t < TIMES[i]:
			return lerpf(LEVELS[i - 1], LEVELS[i], inverse_lerp(TIMES[i - 1], TIMES[i], t))
	return LEVELS[-1]

## When the timetable expects the water at this height.
static func due(y: float) -> float:
	for i in range(1, LEVELS.size()):
		if y < LEVELS[i]:
			return lerpf(TIMES[i - 1], TIMES[i], inverse_lerp(LEVELS[i - 1], LEVELS[i], y))
	return TIMES[-1]

func _physics_process(delta: float) -> void:
	if not running or not is_instance_valid(_player) or Story.in_cutscene or not Coop.players().any(func(p: Player) -> bool: return p.alive):
		return
	clock += delta
	if not Coop.guest:
		_rise(delta)
	_water.global_position = Vector3(_player.global_position.x, sea, _player.global_position.z)
	if not _player.alive:
		return
	var y := _player.global_position.y
	_bits.global_position = _player.global_position + Vector3(0, -0.5, 0)
	_push(delta)
	if is_instance_valid(_roar):
		_roar.volume_db = lerpf(_roar.volume_db, lerpf(-4.0, -24.0, clampf((y - sea) / 14.0, 0.0, 1.0)), delta * 2.0)
	if fmod(clock, 0.5) < delta and not Coop.guest:
		Fx.shake(0.10 + 0.05 * sin(clock * 0.7))

func _rise(delta: float) -> void:
	var y := _lowest().global_position.y
	var late := clock - due(y - 2.0)
	var goal := minf(_height(clock), y - 1.6)
	if late > (FIRST_MERCY if y < 24.0 else MERCY):
		goal = minf(_height(clock), y + 1.5)
	sea = move_toward(sea, maxf(goal, sea), delta * lerpf(5.0, 14.0, clampf((y - sea) / 40.0, 0.0, 1.0)))
	_told -= delta
	if _told <= 0.0 and Coop.together():
		_told = 0.25
		Coop.tell(self, &"sea", [clock, sea], true)
	for p in Coop.players():
		var wet: float = _wet.get(p, 0.0) + delta if p.alive and sea > p.global_position.y + 0.7 else 0.0
		if wet > 0.6:
			wet = 0.35
			p.take_hit(Hit.make(14.0, &"acid", null, p.aim_point(), Vector3.UP, 1.0))
		_wet[p] = wet

## A place on the way out, this far on from here.
func ahead(here: Vector3, reach: float) -> Vector3:
	var best := INF
	var leg := 0
	var at := here
	for i in _path.size() - 1:
		var near := Geometry3D.get_closest_point_to_segment(here, _path[i], _path[i + 1])
		if near.distance_squared_to(here) < best:
			best = near.distance_squared_to(here)
			leg = i
			at = near
	for i in range(leg + 1, _path.size()):
		var step := at.distance_to(_path[i])
		if step >= reach:
			return at.move_toward(_path[i], reach)
		reach -= step
		at = _path[i]
	return at

## The breath goes the way out goes.
func _push(delta: float) -> void:
	var here := _player.global_position
	var best := INF
	var dir := Vector3.ZERO
	for i in _path.size() - 1:
		var near := Geometry3D.get_closest_point_to_segment(here, _path[i], _path[i + 1])
		var gap := near.distance_squared_to(here)
		if gap < best:
			best = gap
			dir = (_path[i + 1] - _path[i]).normalized()
	var wish := _player.velocity * Vector3(1, 0, 1)
	dir.y = 0.0
	if best < 60.0 and wish.dot(dir) > 1.0 and wish.length() < 9.5:
		_player.motor.blow(dir * 14.0, delta)
