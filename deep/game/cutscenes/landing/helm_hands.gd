class_name HelmHands extends Node3D
# Marlow's gloves and oilskin sleeves as they are in play, on two arms that reach for whatever they are given.
# Everything is in this node's own space: put it in the boat, or in the world. Nothing here keeps time.

const ARMS: PackedScene = preload("res://models/gear/fp_arms.glb")
const UPPER := 0.3
const LOWER := 0.275
## The arms of somebody of 1.98 m are longer than the model's; the sleeves stretch by this at most.
const LONGER := 1.14
## From the wrist to the middle of a bar held in the fist: along the hand, and out of the palm.
const PALM := Vector2(0.088, 0.036)
const FIST := [0.95, 1.25, 0.8]
const THUMB := [0.35, 0.5, 0.4]
## Where the plain cloth of the sleeve is on the texture.
const SLEEVE := Rect2(0.47, 0.75, 0.5, 0.24)
## How far the sleeves run on behind the shoulder in the model, and from where on that is all there is.
const RUN_ON := 0.16
const END := 0.12
const FINGERS: Array[String] = ["index", "middle", "ring", "pinky", "thumb"]

## Straightens the first finger, left and right: 1 to press something with it.
var pointing: Array[float] = [0.0, 0.0]
## Spreads the fingers of an open hand, left and right.
var spread: Array[float] = [0.0, 0.0]

var _bones: Skeleton3D
var _ids := {}
var _wrists: Array[MeshInstance3D] = []
## For whoever sees Marlow from behind: cloth over the ends of the sleeves, which in play run on well behind the shoulder.
var _arms: MeshInstance3D
var _long: Mesh
var _short: ArrayMesh
var _shoulders: Array[MeshInstance3D] = []

static func make(under: Node3D) -> HelmHands:
	var out := HelmHands.new()
	out._build()
	under.add_child(out)
	return out

func _build() -> void:
	var scene: Node3D = ARMS.instantiate()
	add_child(scene)
	for clips: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		clips.active = false
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 2.0
	_bones = scene.find_children("*", "Skeleton3D", true, false)[0]
	# In play nobody sees into the cuffs, nor a sharply bent elbow. Here the cloth has an inside, and there is a wrist in it.
	var cloth: BaseMaterial3D
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		cloth = m.get_active_material(0).duplicate()
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = cloth
		_arms = m
		_long = m.mesh
	var sleeve := cloth.duplicate() as BaseMaterial3D
	sleeve.uv1_offset = Vector3(SLEEVE.position.x, SLEEVE.position.y, 0)
	sleeve.uv1_scale = Vector3(SLEEVE.size.x, SLEEVE.size.y, 1)
	var wrist := CylinderMesh.new()
	wrist.top_radius = 0.03
	wrist.bottom_radius = 0.049
	wrist.height = 0.1
	wrist.radial_segments = 24
	wrist.rings = 1
	for side in 2:
		var fill := MeshInstance3D.new()
		fill.mesh = wrist
		fill.material_override = sleeve
		add_child(fill)
		_wrists.append(fill)

## Seen from outside the arms end in a coat, not in the air.
func cover(cloth: Material) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.096
	ball.height = 0.192
	ball.radial_segments = 32
	ball.rings = 16
	ball.material = cloth
	for side in 2:
		var over := MeshInstance3D.new()
		over.mesh = ball
		add_child(over)
		_shoulders.append(over)

	var arrays := _long.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		if points[i].z > END:
			points[i].z -= RUN_ON
	arrays[Mesh.ARRAY_VERTEX] = points
	_short = ArrayMesh.new()
	_short.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

func seen_from_outside(on: bool) -> void:
	if _short:
		_arms.mesh = _short if on else _long
	for over in _shoulders:
		over.visible = on

## A bar held in the fist: `at` is its middle, `along` runs from the little finger to the thumb, `tip` is where the
## knuckles point. Gives the wrist.
static func round_bar(side: int, at: Vector3, along: Vector3, tip: Vector3) -> Transform3D:
	var y := (tip - along * tip.dot(along)).normalized()
	var x := along.normalized() * (1.0 if side == 0 else -1.0)
	var hand := Basis(x, y, x.cross(y))
	return Transform3D(hand, at - y * PALM.x + hand.z * PALM.y)

## Bring one arm from a shoulder to a wrist: +Y of the wrist runs to the fingers, +Z out of the back of the hand.
## `curl` 0 is an open hand, 1 a fist. `pole` is the way the elbow goes.
func pose(side: int, shoulder: Vector3, wrist: Transform3D, curl := 1.0, pole := Vector3.INF) -> void:
	var out := side * 2.0 - 1.0
	var end := "_r" if side else "_l"
	if pole == Vector3.INF:
		pole = Vector3(out * 0.55, -1.0, 0.25)
	var from := shoulder
	var way := wrist.origin - from
	var stretch := clampf(way.length() / ((UPPER + LOWER) * 0.985), 1.0, LONGER)
	var upper := UPPER * stretch
	var lower := LOWER * stretch
	# A shoulder goes with a reach that is longer still.
	if way.length() > (upper + lower) * 0.995:
		from = wrist.origin - way.normalized() * (upper + lower) * 0.995
		way = wrist.origin - from
	var gap := maxf(way.length(), 0.12)
	var along := (upper * upper - lower * lower + gap * gap) / (2.0 * gap)
	var bend := (pole - way.normalized() * pole.dot(way.normalized())).normalized()
	var elbow := from + way.normalized() * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	var hand := wrist.basis.orthonormalized()
	# The forearm turns with the hand, the upper arm only a little of the way.
	# The upper sleeve goes all the way to a stretched elbow; the forearm keeps its length, and with it the watch its place.
	_bone("upper_arm" + end, Transform3D(_towards(elbow - from, hand.x).scaled_local(Vector3(1, stretch, 1)), from))
	_bone("forearm" + end, Transform3D(_towards(wrist.origin - elbow, hand.x), elbow))
	_bone("hand" + end, Transform3D(hand, wrist.origin))
	if _shoulders:
		var down := _towards(elbow - from, hand.x)
		_shoulders[side].transform = Transform3D(down.scaled_local(Vector3(1.0, 1.5, 1.0)), from + down.y * 0.02)
	var sleeve := _towards(wrist.origin - elbow, hand.x)
	_wrists[side].transform = Transform3D(sleeve, wrist.origin - sleeve.y * 0.0275)
	for finger in FINGERS:
		var straight := pointing[side] if finger == "index" else 0.0
		for joint in 3:
			var bent: float = (THUMB if finger == "thumb" else FIST)[joint]
			bent *= lerpf(0.1, 1.0, curl) * (1.0 - 0.94 * straight)
			var id := _id("%s_%d%s" % [finger, joint + 1, end])
			var turn := Quaternion(Vector3.RIGHT, -bent)
			if joint == 0 and finger != "thumb":
				var fan: float = {"index": -0.16, "middle": -0.04, "ring": 0.08, "pinky": 0.2}[finger]
				turn = Quaternion(Vector3.BACK, -fan * out * spread[side]) * turn
			_bones.set_bone_pose_rotation(id, _bones.get_bone_rest(id).basis.get_rotation_quaternion() * turn)

static func _towards(way: Vector3, right: Vector3) -> Basis:
	var y := way.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

func _id(bone: String) -> int:
	if not _ids.has(bone):
		_ids[bone] = _bones.find_bone(bone)
	return _ids[bone]

func _bone(bone: String, at: Transform3D) -> void:
	_bones.set_bone_global_pose(_id(bone), _bones.global_transform.affine_inverse() * global_transform * at)
