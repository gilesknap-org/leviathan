class_name HelmAim extends SkeletonModifier3D
# Tully's arms, on top of the clip: held clear of what stands before them, and the pointing hand laid on something by turning the
# whole arm at the shoulder.

## In the world, a point the claw is to lie on. Only the way there counts, and `weight` says how much of it.
var target := Vector3.ZERO
var weight := 0.0
## Degrees forward and up: right shoulder, right elbow, left shoulder, left elbow.
var held := Vector4.ZERO
var _arm := -1
var _tip := -1

func _process_modification_with_delta(_delta: float) -> void:
	var bones := get_skeleton()
	if not bones:
		return
	_turn(bones, "upper_arm_r", held.x)
	_turn(bones, "forearm_r", held.y)
	_turn(bones, "upper_arm_l", held.z)
	_turn(bones, "forearm_l", held.w)
	if weight <= 0.0:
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

func _turn(bones: Skeleton3D, bone: String, by: float) -> void:
	var at := bones.find_bone(bone)
	var pose := bones.get_bone_global_pose(at)
	pose.basis = Basis(Vector3.RIGHT, deg_to_rad(by)) * pose.basis
	bones.set_bone_global_pose(at, pose)

## The point on a line of sight that the claw can reach: where the line passes the shoulder at the arm's length.
func along(eye: Vector3, way: Vector3) -> Vector3:
	var bones := get_skeleton()
	var shoulder := bones.global_transform * bones.get_bone_global_pose(bones.find_bone("upper_arm_r")).origin
	var reach := shoulder.distance_to(bones.global_transform * bones.get_bone_global_pose(bones.find_bone("claw_a2_r")).origin)
	var from := eye - shoulder
	var b := from.dot(way)
	return eye + way * (-b + sqrt(maxf(b * b - from.length_squared() + reach * reach, 0.0)))
