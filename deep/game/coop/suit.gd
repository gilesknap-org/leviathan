class_name CoopSuit extends SkeletonModifier3D
# Marlow's or Moss's body (docs/PEOPLE_RIG.md). Clips move it; on top of them its owner puts hands, gaze and feet where
# the game needs them, in `shaped`. Places are the skeleton's: the feet at zero, the face to -Z.

signal shaped

const WHO: Array[String] = ["marlow", "moss"]
const LIMBS := {arm = ["upperarm", "forearm", "hand", Vector3.BACK], leg = ["thigh", "shin", "foot", Vector3.FORWARD]}

var info := {}
var bones: Skeleton3D
var clips: AnimationPlayer
var lamp := SpotLight3D.new()
## The hands as `aim` holds them, looking level.
var grip: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]

## From hip to ankle, straight.
var leg := 0.8

var _lens := StandardMaterial3D.new()
var _curl := {}

## A body for player `number`, not yet in the tree.
static func body(number: int) -> CoopSuit:
	var path := "res://models/people/%s" % WHO[number]
	var suit := CoopSuit.new()
	suit.info = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var model: Node3D = (load(path + ".glb") as PackedScene).instantiate()
	suit.clips = model.find_children("*", "AnimationPlayer", true, false)[0]
	suit.bones = model.find_children("*", "Skeleton3D", true, false)[0]
	suit.bones.add_child(suit)
	suit.leg = suit.rest("thigh_r").origin.y - suit.rest("foot_r").origin.y
	suit._light(number)
	return suit

## What to hang in the scene.
func model() -> Node3D:
	return clips.get_parent()

func _light(number: int) -> void:
	var at := BoneAttachment3D.new()
	bones.add_child(at)
	at.bone_name = info.lamp_bone
	at.add_child(lamp)
	lamp.rotation.x = PI * 0.5
	lamp.light_color = CoopPlayer.LAMPS[number]
	lamp.light_energy = 3.2
	lamp.spot_range = 20.0
	lamp.spot_angle = 25.0
	lamp.spot_angle_attenuation = 1.3
	lamp.light_volumetric_fog_energy = 0.5
	_lens.albedo_color = CoopPlayer.LAMPS[number]
	_lens.roughness = 0.2
	_lens.emission = CoopPlayer.LAMPS[number]
	_lens.emission_energy_multiplier = 5.0
	(bones.get_node(NodePath(info.lens_object)) as MeshInstance3D).material_override = _lens

func lit(on: bool) -> void:
	lamp.visible = on
	_lens.emission_enabled = on

func _ready() -> void:
	clips.playback_default_blend_time = 0.18
	for clip in clips.get_animation_list():
		if info[String(clip)].loop:
			clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	clips.play(&"aim")
	clips.advance(0)
	for side in 2:
		grip[side] = bones.get_bone_global_pose(_bone("hand", side)).basis.orthonormalized()
		for part: String in ["thumb1", "thumb2", "index1", "index2", "fingers1", "fingers2"]:
			_curl[_bone(part, side)] = bones.get_bone_pose_rotation(_bone(part, side))
	clips.play(&"idle", 0.0)
	clips.advance(0)

func play(clip: StringName, speed := 1.0) -> void:
	if clips.current_animation != clip:
		clips.play(clip)
	clips.speed_scale = speed

func _process_modification() -> void:
	shaped.emit()

# ---- bones -------------------------------------------------------------

## The person's left is side 0, their right side 1.
func _bone(part: String, side: int) -> int:
	return bones.find_bone(part + ("_r" if side else "_l"))

func at(bone: String) -> Transform3D:
	return bones.get_bone_global_pose(bones.find_bone(bone))

func limb(part: String, side: int) -> Vector3:
	return bones.get_bone_global_pose(_bone(part, side)).origin

func rest(bone: String) -> Transform3D:
	return bones.get_bone_global_rest(bones.find_bone(bone))

## Turn a bone, and all that hangs on it, about its own joint.
func turn(bone: String, by: Basis) -> void:
	_face(bones.find_bone(bone), by * at(bone).basis)

## Turn a bone until what looked ahead at rest looks along `way`.
func look(bone: String, way: Basis) -> void:
	_face(bones.find_bone(bone), way * rest(bone).basis)

func _face(bone: int, basis: Basis, weight := 1.0) -> void:
	var pose := bones.get_bone_global_pose(bone)
	pose.basis = pose.basis.orthonormalized().slerp(basis.orthonormalized(), weight)
	bones.set_bone_global_pose(bone, pose)

## Bend an arm or a leg so that its wrist or ankle comes to `to`, with the joint towards `pole`.
func reach(kind: StringName, side: int, to: Vector3, pole: Vector3, weight := 1.0) -> void:
	if weight < 0.01:
		return
	var l: Array = LIMBS[kind]
	var a := _bone(l[0], side)
	var b := _bone(l[1], side)
	var c := _bone(l[2], side)
	var rests: Array[Vector3] = [bones.get_bone_global_rest(a).origin, bones.get_bone_global_rest(b).origin, bones.get_bone_global_rest(c).origin]
	var upper := rests[0].distance_to(rests[1])
	var lower := rests[1].distance_to(rests[2])
	var from := bones.get_bone_global_pose(a).origin
	var way := to - from
	var gap := clampf(way.length(), absf(upper - lower) + 0.05, upper + lower - 0.005)
	way = way.normalized() if way.length() > 0.001 else Vector3.DOWN
	var bend := pole - way * pole.dot(way)
	bend = bend.normalized() if bend.length() > 0.001 else Vector3.FORWARD
	var along := (upper * upper - lower * lower + gap * gap) / (2.0 * gap)
	var joint := from + way * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	_face(a, _frame(joint - from, bend) * _frame(rests[1] - rests[0], l[3]).inverse() * bones.get_bone_global_rest(a).basis, weight)
	_face(b, _frame(from + way * gap - joint, bend) * _frame(rests[2] - rests[1], l[3]).inverse() * bones.get_bone_global_rest(b).basis, weight)

static func _frame(along: Vector3, front: Vector3) -> Basis:
	var y := along.normalized()
	var z := (front - y * front.dot(y)).normalized()
	return Basis(y.cross(z), y, z)

## The hand as `aim` has it for somebody looking along `sight`, and its fingers too when it is `closed` round something.
func hold(side: int, sight: Basis, weight := 1.0, closed := true) -> void:
	if weight < 0.01:
		return
	_face(_bone("hand", side), sight * grip[side], weight)
	if not closed:
		return
	for part: String in ["thumb1", "thumb2", "index1", "index2", "fingers1", "fingers2"]:
		var bone := _bone(part, side)
		bones.set_bone_pose_rotation(bone, bones.get_bone_pose_rotation(bone).slerp(_curl[bone], weight))

## Point a foot the way it pointed before its leg was moved.
func keep_foot(side: int, sole: Basis) -> void:
	_face(_bone("foot", side), sole)
