class_name HelmAim extends SkeletonModifier3D
# Lays Tully's pointing hand on something: turns the whole arm at the shoulder, on top of the clip.

## In the world, a point the claw is to lie on. Only the way there counts, and `weight` says how much of it.
var target := Vector3.ZERO
var weight := 0.0
var _arm := -1
var _tip := -1

func _process_modification_with_delta(_delta: float) -> void:
	var bones := get_skeleton()
	if weight <= 0.0 or not bones:
		return
	if _arm < 0:
		_arm = bones.find_bone("upper_arm_r")
		_tip = bones.find_bone("claw_a2_r")
	var arm := bones.get_bone_global_pose(_arm)
	var now := bones.get_bone_global_pose(_tip).origin - arm.origin
	var wanted := bones.global_transform.affine_inverse() * target - arm.origin
	var turn := Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), wanted.normalized()), weight)
	arm.basis = Basis(turn) * arm.basis
	bones.set_bone_global_pose(_arm, arm)

## The point on a line of sight that the claw can reach: where the line passes the shoulder at the arm's length.
func along(eye: Vector3, way: Vector3) -> Vector3:
	var bones := get_skeleton()
	var shoulder := bones.global_transform * bones.get_bone_global_pose(bones.find_bone("upper_arm_r")).origin
	var reach := shoulder.distance_to(bones.global_transform * bones.get_bone_global_pose(bones.find_bone("claw_a2_r")).origin)
	var from := eye - shoulder
	var b := from.dot(way)
	return eye + way * (-b + sqrt(maxf(b * b - from.length_squared() + reach * reach, 0.0)))
