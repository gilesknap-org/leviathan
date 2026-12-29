extends Node3D
# A piece torn off a creature, as it was drawn at that moment. It borrows the creature's own mesh and
# keeps a still copy of the bones: baking one waits for the graphics card and loses the simpler meshes for afar.

## Middle of the piece in the space of the mesh it came from.
var middle := Vector3.ZERO
var _bones: Array[RID] = []

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for rid in _bones:
			RenderingServer.free_rid(rid)

## One in so many points is enough to find the middle.
const EVERY := 40
## By mesh: the points, and the four bones and weights of each. Read once, as that waits for the card too: see Warmup.
static var _samples := {}

static func measure(mesh: Mesh) -> Array:
	var key := mesh.get_instance_id()
	if not _samples.has(key):
		var points := PackedVector3Array()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var all: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if not arrays[Mesh.ARRAY_BONES]:
				continue
			var each: int = arrays[Mesh.ARRAY_BONES].size() / all.size()
			for i in range(0, all.size(), EVERY):
				points.append(all[i])
				for k in 4:
					bones.append(arrays[Mesh.ARRAY_BONES][i * each + k])
					weights.append(arrays[Mesh.ARRAY_WEIGHTS][i * each + k])
		_samples[key] = [points, bones, weights]
	return _samples[key]

## False if the mesh has no bones.
func find_middle(cover: MeshInstance3D) -> bool:
	var from := _pose(cover)
	if not from.is_valid():
		return false
	var sample := measure(cover.mesh)
	var points: PackedVector3Array = sample[0]
	if points.is_empty():
		return false
	var bones: PackedInt32Array = sample[1]
	var weights: PackedFloat32Array = sample[2]
	var poses: Array[Transform3D] = []
	for i in RenderingServer.skeleton_get_bone_count(from):
		poses.append(RenderingServer.skeleton_bone_get_transform(from, i))
	var box := AABB()
	for i in points.size():
		var at := Vector3.ZERO
		for k in range(i * 4, i * 4 + 4):
			if weights[k] > 0.0:
				at += poses[bones[k]] * points[i] * weights[k]
		box = box.expand(at) if i else AABB(at, Vector3.ZERO)
	middle = box.get_center()
	return true

## Call once in the tree.
func take(cover: MeshInstance3D, paints: Array[Material]) -> void:
	var from := _pose(cover)
	if not from.is_valid():
		return
	var still := RenderingServer.skeleton_create()
	_bones.append(still)
	var count := RenderingServer.skeleton_get_bone_count(from)
	RenderingServer.skeleton_allocate_data(still, count)
	for i in count:
		var pose := RenderingServer.skeleton_bone_get_transform(from, i)
		pose.origin -= middle
		RenderingServer.skeleton_bone_set_transform(still, i, pose)
	var piece := MeshInstance3D.new()
	piece.mesh = cover.mesh
	piece.lod_bias = cover.lod_bias
	for i in paints.size():
		piece.set_surface_override_material(i, paints[i])
	add_child(piece)
	RenderingServer.instance_attach_skeleton(piece.get_instance(), still)

static func _pose(cover: MeshInstance3D) -> RID:
	var bound := cover.get_skin_reference()
	return bound.get_skeleton() if bound else RID()
