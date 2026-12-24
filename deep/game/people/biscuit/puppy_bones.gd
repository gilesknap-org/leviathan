class_name PuppyBones extends SkeletonModifier3D
# Makes a small warden look young: big head, big feet, short shield. Only for the stand-in; the real Biscuit is modelled so.

const SIZES := {head = 1.7, foot_r = 2.0, foot_l = 2.0, hoof_r = 1.8, hoof_l = 1.8, shield = 0.55, fil1_r = 1.5, fil1_l = 1.5, fil3_r = 1.4, fil3_l = 1.4}
## Radians the head is turned and tipped, after the clip has posed it.
var look := Vector2.ZERO
var tilt := 0.0

func _process_modification_with_delta(_delta: float) -> void:
	var s := get_skeleton()
	for bone: String in SIZES:
		var i := s.find_bone(bone)
		if i >= 0:
			s.set_bone_pose_scale(i, Vector3.ONE * float(SIZES[bone]))
	var head := s.find_bone("head")
	if head >= 0:
		s.set_bone_pose_rotation(head, s.get_bone_pose_rotation(head) * Quaternion.from_euler(Vector3(look.y, look.x, tilt)))
