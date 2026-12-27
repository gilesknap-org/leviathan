extends Object
# Hands of a suited body on things that are there: a bar, a rail, a head. Called while the body takes its pose (CoopSuit.shaped).

const JOINTS: Array[String] = ["thumb1", "thumb2", "index1", "index2", "fingers1", "fingers2"]

## Close hand `side` round what is at `point`, in the world. `thumb` is the way its thumb points, `palm` the way its palm faces;
## `elbow`, in the body's own directions, the way the elbow goes. `closed` 1 is a fist round a bar, 0 leaves the fingers as the clip has them.
static func close(suit: CoopSuit, side: int, point: Vector3, thumb: Vector3, palm: Vector3, elbow: Vector3, weight := 1.0, closed := 1.0) -> void:
	if weight < 0.01:
		return
	var here := suit.bones.global_transform.affine_inverse()
	var up := (here.basis * thumb).normalized()
	var z := here.basis * palm
	z = (z - up * z.dot(up)).normalized()
	# The prop bone lies in the grip, y towards the thumb, z out of the palm
	var held := Basis(up.cross(z), up, z)
	var end := "_r" if side else "_l"
	var grip := suit.rest("hand" + end).affine_inverse() * suit.rest("prop" + end)
	var hand := held * grip.basis.orthonormalized().inverse()
	suit.reach(&"arm", side, here * point - hand * grip.origin, elbow, weight)
	suit._face(suit._bone("hand", side), hand, weight)
	for part in JOINTS:
		var bone := suit._bone(part, side)
		suit.bones.set_bone_pose_rotation(bone, suit.bones.get_bone_pose_rotation(bone).slerp(suit._curl[bone], weight * closed))
