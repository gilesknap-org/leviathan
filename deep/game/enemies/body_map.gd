class_name BodyMap
# Finds the solid parts of a creature from its skinned mesh: one box per major bone, in that
# bone's own space. Hitboxes and ragdolls are both made from it. Measured once per creature.

const MOST := 20
## A creature with a part longer than this gets finer boxes: folded into twenty, it is mostly air.
const GIANT := 3.5
const GIANT_MOST := 40
const GIANT_LEAST := 0.45
## Share of a bone's outermost points to ignore on each side: spikes, claws and webs.
const TRIM := 0.05

class Part:
	var bone: int
	var parent := -1
	var box: AABB

static var _known := {}

## `without` names meshes to leave out: plates and what they cover are measured with single().
## `keep` is a bone that has a box of its own however small.
static func parts(id: StringName, skeleton: Skeleton3D, without: Array = [], keep := -1) -> Array[Part]:
	if not _known.has(id):
		# Keep the original physical outline when a new skin redistributes vertices.
		# Without this, the five percent trim moves hitboxes even on identical surfaces.
		var path := "res://models/creatures/%s_bounds.json" % id
		if FileAccess.file_exists(path):
			var fixed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			var result: Array[Part] = []
			for bone in skeleton.get_bone_count():
				var name := skeleton.get_bone_name(bone)
				if fixed.has(name):
					var row: Array = fixed[name]
					var part := Part.new()
					part.bone = bone
					part.parent = skeleton.find_bone(row[0]) if row[0] else -1
					part.box = AABB(Vector3(row[1], row[2], row[3]), Vector3(row[4], row[5], row[6]))
					result.append(part)
			_known[id] = result
		else:
			_known[id] = _measure(skeleton, without, keep)
	return _known[id]

## One separate mesh, on the bone that carries most of it.
static func single(skeleton: Skeleton3D, node: MeshInstance3D) -> Part:
	var boxes := {}
	for s in node.mesh.get_surface_count():
		_gather(skeleton, node, s, boxes)
	var out: Part
	for bone: int in boxes:
		if not out or (boxes[bone] as AABB).get_volume() > out.box.get_volume():
			out = Part.new()
			out.bone = bone
			out.box = boxes[bone]
	return out

static func _measure(skeleton: Skeleton3D, without: Array, keep: int) -> Array[Part]:
	var boxes := {}
	for node: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if node.skin and node.mesh is ArrayMesh and String(node.name) not in without:
			for s in node.mesh.get_surface_count():
				_gather(skeleton, node, s, boxes)
	var least := 0.0
	for box: AABB in boxes.values():
		least = maxf(least, box.get_longest_axis_size())
	var most := GIANT_MOST if least > GIANT else MOST
	least = GIANT_LEAST if least > GIANT else least * 0.22
	# Children come after their parents, so walk backwards and fold small bones inwards.
	for bone in range(skeleton.get_bone_count() - 1, -1, -1):
		if bone != keep and boxes.has(bone) and (boxes[bone] as AABB).get_longest_axis_size() < least:
			_fold(skeleton, bone, boxes)
	while boxes.size() > most:
		var smallest := -1
		for bone: int in boxes:
			if bone != keep and _parent(skeleton, bone, boxes) >= 0 and (smallest < 0 or boxes[bone].get_longest_axis_size() < boxes[smallest].get_longest_axis_size()):
				smallest = bone
		if smallest < 0:
			break
		_fold(skeleton, smallest, boxes)
	var out: Array[Part] = []
	for bone in skeleton.get_bone_count():
		if boxes.has(bone):
			var part := Part.new()
			part.bone = bone
			part.parent = _parent(skeleton, bone, boxes)
			part.box = boxes[bone]
			out.append(part)
	return out

static func _gather(skeleton: Skeleton3D, node: MeshInstance3D, surface: int, boxes: Dictionary) -> void:
	var arrays := (node.mesh as ArrayMesh).surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null or points.is_empty():
		return
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var binds: Array[Transform3D] = []
	var targets := PackedInt32Array()
	for i in node.skin.get_bind_count():
		binds.append(node.skin.get_bind_pose(i))
		var named := node.skin.get_bind_name(i)
		targets.append(skeleton.find_bone(named) if named else node.skin.get_bind_bone(i))
	var clouds := {}
	for v in points.size():
		var best := v * each
		for k in range(best + 1, (v + 1) * each):
			if weights[k] > weights[best]:
				best = k
		# Vertices shared between bones only blur the outline of both.
		if weights[best] < 0.6:
			continue
		var bone := targets[bones[best]]
		var at := binds[bones[best]] * points[v]
		if not clouds.has(bone):
			clouds[bone] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
		for axis in 3:
			clouds[bone][axis].append(at[axis])
	for bone: int in clouds:
		var low := Vector3.ZERO
		var high := Vector3.ZERO
		for axis in 3:
			var line: PackedFloat32Array = clouds[bone][axis]
			line.sort()
			var cut := int(line.size() * TRIM)
			low[axis] = line[cut]
			high[axis] = line[line.size() - 1 - cut]
		var box := AABB(low, high - low)
		boxes[bone] = (boxes[bone] as AABB).merge(box) if boxes.has(bone) else box

static func _parent(skeleton: Skeleton3D, bone: int, boxes: Dictionary) -> int:
	var up := skeleton.get_bone_parent(bone)
	while up >= 0 and not boxes.has(up):
		up = skeleton.get_bone_parent(up)
	return up

static func _fold(skeleton: Skeleton3D, bone: int, boxes: Dictionary) -> void:
	var up := _parent(skeleton, bone, boxes)
	if up < 0:
		return
	var to := Transform3D.IDENTITY
	var walk := bone
	while walk != up:
		to = skeleton.get_bone_rest(walk) * to
		walk = skeleton.get_bone_parent(walk)
	boxes[up] = (boxes[up] as AABB).merge(to * (boxes[bone] as AABB))
	boxes.erase(bone)
