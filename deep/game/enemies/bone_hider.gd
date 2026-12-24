class_name BoneHider extends SkeletonModifier3D
# Shrinks lost limbs to nothing after animation has posed them.

var _bones := {}

func hide_bone(index: int) -> void:
	if index >= 0:
		_bones[index] = true

func show_bone(index: int) -> void:
	_bones.erase(index)
	if index >= 0:
		get_skeleton().set_bone_pose_scale(index, Vector3.ONE)

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for index: int in _bones:
		skeleton.set_bone_pose_scale(index, Vector3.ONE * 0.001)
