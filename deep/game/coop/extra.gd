class_name CoopExtra extends Node3D
# The other player in a cutscene: their body, standing where the scene wants it and doing as it says. Made by
# Staging.other(). Whoever they really are stands wherever the scene found them, unseen.

## What they do when nothing else is asked of them.
var rest := &"idle"
var suit: CoopSuit

var _at: Variant
## How far the head has turned: about the neck, in the body's own directions.
var _head := Vector2.ZERO
var _path := PackedVector3Array()

func setup(number: int, clip: StringName) -> void:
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

func _process(delta: float) -> void:
	if _path:
		var to := _path[0] - position
		to.y = 0.0
		if to.length() < 0.06:
			_path.remove_at(0)
			if _path.is_empty():
				play(rest)
		else:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
			position += to.normalized() * minf(float(suit.info[String(suit.clips.current_animation)].speed) * delta, to.length())
	elif not suit.clips.is_playing():
		play(rest)
	var want := Vector2.ZERO
	if _at != null:
		var way := to_local((_at as Node3D).global_position if _at is Node3D else (get_parent() as Node3D).to_global(_at)) - Vector3.UP * float(suit.info.eye_height)
		want = Vector2(clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.7, 0.7), clampf(atan2(-way.x, -way.z), -1.2, 1.2))
	_head = _head.lerp(want, 1.0 - exp(-5.0 * delta))

func _shape() -> void:
	if _head.length() > 0.01:
		suit.turn("chest", Basis(Vector3.UP, _head.y * 0.25))
		suit.turn("head", Basis.from_euler(Vector3(_head.x, _head.y * 0.75, 0)))
