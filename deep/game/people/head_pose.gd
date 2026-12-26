class_name HeadPose extends SkeletonModifier3D
# Turns the head towards something, and opens the jaw, on top of whatever animation is playing.

const HEADS: Array[String] = ["head", "Head", "mixamorig:Head"]
const NECKS: Array[String] = ["neck", "Neck", "mixamorig:Neck"]
const JAWS: Array[String] = ["jaw", "Jaw", "mouth"]
const JAW_OPEN := 0.3

## Yaw and pitch in radians, seen from the figure.
var look := Vector2.ZERO
var jaw := 0.0
## How far they bend forward, in radians, half in the back and half in the chest.
var bow := 0.0
## Off when the mouth is a blend shape.
var jaws := true

var _head := -1
var _neck := -1
var _jaw := -1

func _ready() -> void:
	var bones := get_skeleton()
	_head = _first(bones, HEADS)
	_neck = _first(bones, NECKS)
	_jaw = _first(bones, JAWS)

func _first(bones: Skeleton3D, names: Array[String]) -> int:
	for bone in names:
		if bones.find_bone(bone) >= 0:
			return bones.find_bone(bone)
	return -1

func _process_modification() -> void:
	var bones := get_skeleton()
	if not bones:
		return
	if bow > 0.005:
		for part: String in ["spine", "chest"]:
			if bones.find_bone(part) >= 0:
				_turn(bones, bones.find_bone(part), Vector2(0, -bow * 0.5))
	if _neck >= 0 and _head >= 0:
		_turn(bones, _neck, look * 0.4)
		_turn(bones, _head, look * 0.6)
	elif _head >= 0:
		_turn(bones, _head, look)
	if jaws and _jaw >= 0 and jaw > 0.01:
		var pose := bones.get_bone_global_pose(_jaw)
		pose.basis = Basis(Vector3.RIGHT, -jaw * JAW_OPEN) * pose.basis
		bones.set_bone_global_pose(_jaw, pose)

func _turn(bones: Skeleton3D, bone: int, by: Vector2) -> void:
	var pose := bones.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.UP, by.x) * Basis(Vector3.RIGHT, by.y) * pose.basis
	bones.set_bone_global_pose(bone, pose)
