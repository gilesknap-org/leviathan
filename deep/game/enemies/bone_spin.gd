class_name BoneSpin extends SkeletonModifier3D
# Turns one bone about its own Y after animation has posed it: a saw, a drill, a fan.

var bone := -1
## Turns a second to head for; it winds up and down.
var rate := 0.0

var _now := 0.0
var _angle := 0.0

func _process_modification_with_delta(delta: float) -> void:
	if bone < 0:
		return
	_now = move_toward(_now, rate, 5.0 * delta)
	_angle = fmod(_angle + _now * TAU * delta, TAU)
	var skeleton := get_skeleton()
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion(Vector3.UP, _angle))
