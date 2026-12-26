extends SkeletonModifier3D
# One arm of a survivor, on top of whatever clip plays: the fist goes where a scene wants it, and what they hold with it.
# Add it under the figure with `on`. The places are the world's.

const LIMB := ["upperarm", "forearm", "hand"]
const FINGERS: Array[String] = ["thumb1", "thumb2", "index1", "index2", "fingers1", "fingers2"]

## The middle of the fist: x from the palm to the back of the hand, y towards the thumb, as in the model's `prop` bones.
var fist := Transform3D.IDENTITY
## The way the elbow goes.
var pole := Vector3.DOWN
## 0 leaves the arm to the clip.
var weight := 1.0
## A bone that goes with the fist, and how it lies in it.
var carry := ""
var lies := Transform3D.IDENTITY

var _side := "_r"
var _closed := {}

static func on(who: SurvivorBody, right := true) -> SkeletonModifier3D:
	var out := new()
	out._side = "_r" if right else "_l"
	var bones: Skeleton3D = who.find_children("*", "Skeleton3D", true, false)[0]
	bones.add_child(out)
	# The fist is the one they have at work.
	var clip := who.clip(&"work")
	for part in FINGERS:
		for track in clip.get_track_count():
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and clip.track_get_path(track).get_concatenated_subnames() == part + out._side:
				out._closed[bones.find_bone(part + out._side)] = clip.rotation_track_interpolate(track, 0.0)
	return out

func _process_modification() -> void:
	if weight < 0.01:
		return
	var bones := get_skeleton()
	var ids: Array[int] = []
	var rests: Array[Transform3D] = []
	for part: String in LIMB:
		ids.append(bones.find_bone(part + _side))
		rests.append(bones.get_bone_global_rest(ids[-1]))
	var home := bones.global_transform.affine_inverse()
	var want := home * fist * (rests[2].affine_inverse() * bones.get_bone_global_rest(bones.find_bone("prop" + _side))).affine_inverse()
	var wrist := bones.get_bone_global_pose(ids[2]).origin.lerp(want.origin, weight)
	var upper := rests[0].origin.distance_to(rests[1].origin)
	var lower := rests[1].origin.distance_to(rests[2].origin)
	var from := bones.get_bone_global_pose(ids[0]).origin
	var way := wrist - from
	var gap := clampf(way.length(), absf(upper - lower) + 0.05, upper + lower - 0.005)
	way = way.normalized()
	var out := home.basis * pole
	out = (out - way * out.dot(way)).normalized()
	var along := (upper * upper - lower * lower + gap * gap) / (2.0 * gap)
	var elbow := from + way * along + out * sqrt(maxf(upper * upper - along * along, 0.0))
	_turn(ids[0], CoopSuit._frame(elbow - from, out) * CoopSuit._frame(rests[1].origin - rests[0].origin, Vector3.BACK).inverse() * rests[0].basis)
	_turn(ids[1], CoopSuit._frame(from + way * gap - elbow, out) * CoopSuit._frame(rests[2].origin - rests[1].origin, Vector3.BACK).inverse() * rests[1].basis)
	_turn(ids[2], want.basis)
	for bone: int in _closed:
		bones.set_bone_pose_rotation(bone, bones.get_bone_pose_rotation(bone).slerp(_closed[bone], weight))
	# The thumb goes over the fingers; at work it lies along what is held. Both places are the hand's: x out of its back.
	var palm := bones.get_bone_global_pose(ids[2])
	var over := 1.0 if _side == "_r" else -1.0
	_point("thumb1", "thumb2", palm * Vector3(-0.052 * over, 0.096, 0.02))
	_point("thumb2", "", palm * Vector3(-0.05 * over, 0.125, -0.004))
	if carry:
		var thing := bones.find_bone(carry)
		var held := bones.get_bone_global_pose(bones.find_bone("prop" + _side)) * lies
		bones.set_bone_global_pose(thing, bones.get_bone_global_pose(thing).interpolate_with(held, weight))

func _turn(bone: int, to: Basis) -> void:
	var bones := get_skeleton()
	var pose := bones.get_bone_global_pose(bone)
	pose.basis = pose.basis.orthonormalized().slerp(to.orthonormalized(), weight)
	bones.set_bone_global_pose(bone, pose)

## Turn a bone of the hand so that the next one, or its own end, lies towards a place.
func _point(part: String, next: String, at: Vector3) -> void:
	var bones := get_skeleton()
	var bone := bones.find_bone(part + _side)
	var pose := bones.get_bone_global_pose(bone)
	var now := bones.get_bone_global_pose(bones.find_bone(next + _side)).origin - pose.origin if next else pose.basis.y
	_turn(bone, Basis(Quaternion(now.normalized(), (at - pose.origin).normalized())) * pose.basis)
