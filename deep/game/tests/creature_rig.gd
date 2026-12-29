extends RefCounted
# Local hitbox data, including the post-uncover sizes, and the physical bones
# that would be handed to Jolt. Deliberately independent of the skin and its pose.

static func record(model: EnemyModel) -> Dictionary:
	var result := {hits = [], doll = []}
	var sk := model.skeleton
	for box in model.hitboxes:
		var shape: Shape3D = box.get_child(0).shape
		var size: Vector3 = shape.size if shape is BoxShape3D else Vector3(shape.radius, shape.height if shape is CapsuleShape3D else 0.0, 0)
		var bone := ""
		var at := box.position
		for f in model._followers:
			if f[0] == box:
				bone = sk.get_bone_name(f[1])
				at = f[2]
				break
		result.hits.append(str([box.part, bone, at, shape.get_class(), size, box.multiplier, box.collision_layer]))
	if model.info.height >= RigHitboxes.SMALL:
		var doll := Ragdoll.new()
		for part in BodyMap.parts(model.body.id, sk):
			var bone := doll._bone(sk, part)
			var parent := sk.get_bone_name(part.parent) if part.parent >= 0 else ""
			result.doll.append(str([bone.bone_name, parent, bone.body_offset.origin, bone.get_child(0).shape.size, bone.joint_type]))
			bone.free()
		doll.free()
	return result
