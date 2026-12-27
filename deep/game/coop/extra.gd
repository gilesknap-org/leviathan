class_name CoopExtra extends Node3D
# A player in a cutscene, seen from outside: their body, standing where the scene wants it and doing as it says. Made by
# Staging.other() and Staging.me(). Whoever they really are stands wherever the scene found them, unseen.

## A diving helmet sits on its collar: how far it tips forward and back there, radians, before the neck shows.
const TIP := Vector2(-0.45, 0.16)

## The helmet keeps to TIP. Staging sees to it; the opening film has its own poses.
var seated := false
## How far the back may bend for what TIP leaves over.
var lean := 0.22
## What they do when nothing else is asked of them.
var rest := &"idle"
var suit: CoopSuit
## 0 Marlow, 1 Moss.
var number := 0

var _at: Variant
## How far the head has turned: about the neck, in the body's own directions.
var _head := Vector2.ZERO
var _path := PackedVector3Array()
var _speaking := 0.0
var _clock := 0.0

func setup(number_: int, clip: StringName) -> void:
	number = number_
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	suit = CoopSuit.body(number)
	add_child(suit.model())
	suit.shaped.connect(_shape)
	rest = clip
	play(clip)

func play(clip: StringName) -> void:
	suit.play(clip)

func lit(on: bool) -> void:
	suit.lit(on)

## Look at a point in the set's space, or go on looking at a Node3D; null for straight ahead.
func look(what: Variant) -> void:
	_at = what

## Walk through points on the floor, in the set's space, then go back to `rest`.
func walk(points: PackedVector3Array, clip := &"walk") -> void:
	_path = points
	play(clip)

## A line has begun. There is no mouth to be seen, so the helmet says who speaks.
func speak(seconds: float) -> void:
	_speaking = seconds

## Where the helmet is.
func head() -> Vector3:
	return suit.bones.global_transform * suit.at("head").origin

func _process(delta: float) -> void:
	_clock += delta
	_speaking = maxf(_speaking - delta, 0.0)
	if _path:
		# On to the next point in the same picture: whoever stops for one at each of many is late, and jerks.
		while _path and _off(_path[0]).length() < 0.06:
			_path.remove_at(0)
		if _path.is_empty():
			play(rest)
		else:
			var to := _off(_path[0])
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
			var step := minf(float(suit.info[String(suit.clips.current_animation)].speed) * delta, to.length())
			position += to.normalized() * step + Vector3.UP * (_path[0].y - position.y) * step / to.length()
	elif not suit.clips.is_playing():
		play(rest)
	var want := Vector2.ZERO
	if _at != null:
		var way := to_local((_at as Node3D).global_position if _at is Node3D else (get_parent() as Node3D).to_global(_at)) - Vector3.UP * float(suit.info.eye_height)
		want = Vector2(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.7, 0.7), clampf(atan2(-way.x, -way.z), -1.2, 1.2))
	if _speaking > 0.0:
		want += Vector2(sin(_clock * 5.3) * 0.5 + sin(_clock * 8.9) * 0.5, sin(_clock * 2.3) * 0.6) * 0.09 * minf(_speaking * 2.0, 1.0)
	_head = _head.lerp(want, 1.0 - exp(-5.0 * delta))

## How far off a point is, over the ground.
func _off(point: Vector3) -> Vector3:
	return (point - position) * Vector3(1, 0, 1)

func _shape() -> void:
	if _head.length() > 0.01:
		suit.turn("chest", Basis(Vector3.UP, _head.y * 0.25))
		suit.turn("head", Basis.from_euler(Vector3(_head.x, _head.y * 0.75, 0)))
	if seated:
		_seat()

## Whatever the clip and the look together ask for beyond TIP is done by the back, or not at all.
func _seat() -> void:
	var collar := _turned("chest")
	var tip := (collar.inverse() * _turned("head")).get_euler()
	var over := tip.x - clampf(tip.x, TIP.x, TIP.y)
	if absf(over) < 0.005:
		return
	suit.turn("chest", Basis(collar.x.normalized(), clampf(over, -lean, lean)))
	suit.look("head", _turned("chest") * Basis.from_euler(Vector3(tip.x - over, tip.y, tip.z)))

## How a bone is turned from where it is at rest.
func _turned(bone: String) -> Basis:
	return (suit.at(bone).basis * suit.rest(bone).basis.inverse()).orthonormalized()
