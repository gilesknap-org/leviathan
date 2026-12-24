class_name RigHitboxes
# Puts hitboxes on a creature's skeleton from its sidecar json and bone names.

const LIMBS := {
	&"arm_l": ["upperarm_l", "upper_arm_l", "arm_l", "upperarm.l", "l_arm", "shoulder_l"],
	&"arm_r": ["upperarm_r", "upper_arm_r", "arm_r", "upperarm.r", "r_arm", "shoulder_r"],
	&"leg_l": ["thigh_l", "upleg_l", "upper_leg_l", "leg_l", "thigh.l", "l_leg"],
	&"leg_r": ["thigh_r", "upleg_r", "upper_leg_r", "leg_r", "thigh.r", "r_leg"],
}

static func build(model: EnemyModel) -> void:
	var body := model.body
	var info := model.info
	var radius: float = info.get("radius", body.body_radius)
	var height: float = info.get("height", body.body_height)
	model._add_box(model, Vector3(0, height * 0.5, 0), Vector3(radius * 0.85, height * 0.92, 0), &"body", 1.0)
	var head: String = info.get("head_bone", "head")
	var at := find_bone(model.skeleton, [head])
	if at >= 0:
		model._add_box(_attach(model, at), Vector3.ZERO, Vector3(info.get("head_radius", radius * 0.5), 0, 0), &"head", info.get("head_multiplier", 1.8))
	for bone: String in info.get("weak_bones", []):
		at = find_bone(model.skeleton, [bone])
		if at >= 0:
			model._add_box(_attach(model, at), Vector3.ZERO, Vector3(info.get("weak_radius", radius * 0.55), 0, 0), &"weak", 2.5)
	for part: StringName in LIMBS:
		if body.breakable_parts.has(part):
			at = bone_for(model, part)
			if at >= 0:
				model._add_box(_attach(model, at), Vector3(0, 0.15, 0), Vector3(0.12, 0, 0), part, 0.8)

static func _attach(model: EnemyModel, bone: int) -> BoneAttachment3D:
	var hold := BoneAttachment3D.new()
	model.skeleton.add_child(hold)
	hold.bone_idx = bone
	return hold

static func find_bone(skeleton: Skeleton3D, names: Array) -> int:
	for want: String in names:
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).to_lower() == want.to_lower():
				return i
	return -1

static func bone_for(model: EnemyModel, part: StringName) -> int:
	if part == &"head":
		return find_bone(model.skeleton, [model.info.get("head_bone", "head")])
	if part == &"weak":
		return find_bone(model.skeleton, model.info.get("weak_bones", []))
	return find_bone(model.skeleton, LIMBS.get(part, [String(part)]))
