class_name RigHitboxes
# Puts hitboxes on a creature's skeleton. Small creatures get one forgiving body; the rest get
# a box per major bone, so shots land on what the player sees.

const LIMBS := {
	&"arm_l": ["upperarm_l", "upper_arm_l", "uparm_l", "arm_upper_l", "arm_l", "shoulder_l"],
	&"arm_r": ["upperarm_r", "upper_arm_r", "uparm_r", "arm_upper_r", "arm_r", "shoulder_r"],
	&"leg_l": ["thigh_l", "upleg_l", "upper_leg_l", "leg_l"],
	&"leg_r": ["thigh_r", "upleg_r", "upper_leg_r", "leg_r"],
}
const LIMB_DAMAGE := 0.8
const SMALL := 0.8

static func build(model: EnemyModel) -> void:
	var info := model.info
	var radius: float = info.get("radius", model.body.body_radius)
	var height: float = info.get("height", model.body.body_height)
	if height < SMALL:
		model._add_box(model, Vector3(0, height * 0.5, 0), Vector3(radius * 0.85, height * 0.92, 0), &"body", 1.0)
		_ball(model, bone_for(model, &"head"), radius * 0.4, &"head", info.get("head_multiplier", 1.8))
	else:
		_outline(model)
	_plates(model)
	for bone: String in info.get("weak_bones", []):
		if model.body.breakable_parts.has(StringName(bone)):
			_sac(model, bone, StringName(bone), 1.0)
		elif info.get("sac_mesh"):
			_sac(model, info.sac_mesh, &"weak", 2.0)
		elif bone not in info.get("plates", {}).values() and find_bone(model.skeleton, [bone]) != bone_for(model, &"head"):
			_ball(model, find_bone(model.skeleton, [bone]), info.get("weak_radius", radius * 0.5), &"weak", 2.5)

## Plates that come off, each over a soft core which cannot be hit until it does.
static func _plates(model: EnemyModel) -> void:
	for plate: String in model.info.get("plates", {}):
		var core: String = model.info.plates[plate]
		var cover := model.skin_mesh(plate)
		var part := BodyMap.single(model.skeleton, cover) if cover else null
		if not part:
			continue
		var shape := BoxShape3D.new()
		shape.size = (part.box.size + Vector3.ONE * 0.06).max(Vector3.ONE * 0.12)
		model.follow(model.add_shape(model, Vector3.ZERO, shape, StringName(plate), 1.0), part.bone, part.box.get_center())
		_ball(model, find_bone(model.skeleton, [core]), model.info.get("core_radius", 0.34), StringName(core), 2.2)
		model.part_node(StringName(core)).collision_layer = 0

## A soft part with a mesh of its own, which bursts.
static func _sac(model: EnemyModel, called: String, name: StringName, multiplier: float) -> void:
	var mesh := model.skin_mesh(called)
	var part := BodyMap.single(model.skeleton, mesh) if mesh else null
	if part:
		var ball := SphereShape3D.new()
		ball.radius = part.box.get_longest_axis_size() * 0.55
		var sac := model.add_shape(model, Vector3.ZERO, ball, name, multiplier)
		model.follow(sac, part.bone, part.box.get_center())
		_uncover(model, sac, ball.radius)

## Narrow any box that swallows a sac, so that the sac which is seen is the one that is hit.
static func _uncover(model: EnemyModel, sac: Hitbox, radius: float) -> void:
	for box in model.hitboxes:
		var shape := (box.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if not shape:
			continue
		var at := (box.global_transform.affine_inverse() * sac.global_position).abs()
		var share := at / (shape.size * 0.5)
		var side := share.max_axis_index()
		if share[side] < 1.0:
			shape.size[side] = maxf((at[side] - radius * 0.6) * 2.0, 0.3)

static func _ball(model: EnemyModel, bone: int, radius: float, part: StringName, multiplier: float) -> void:
	if bone >= 0:
		model.follow(model._add_box(model, Vector3.ZERO, Vector3(radius, 0, 0), part, multiplier), bone, Vector3.ZERO)

static func _outline(model: EnemyModel) -> void:
	var weak := {}
	for bone: String in model.info.get("weak_bones", []):
		weak[find_bone(model.skeleton, [bone])] = true
	# A head that is a weak point keeps the shape it is seen in.
	var soft_head: bool = weak.erase(bone_for(model, &"head"))
	var plates := {}
	for bone: String in model.info.get("armor_bones", []):
		plates[find_bone(model.skeleton, [bone])] = true
	var apart: Array = model.info.get("plates", {}).keys() + model.info.get("plates", {}).values() + model.info.get("meshes", {}).get("sacs", []) + [model.info.get("sac_mesh", "")]
	for piece in BodyMap.parts(model.body.id, model.skeleton, apart, bone_for(model, &"head") if soft_head else -1):
		if weak.has(piece.bone):
			continue
		var part := &"armour" if plates.has(piece.bone) else part_of(model, piece.bone)
		var multiplier := 1.0
		if part == &"head":
			multiplier = model.info.get("head_multiplier", 2.5 if soft_head else 1.8)
		elif part not in [&"body", &"armour"]:
			multiplier = LIMB_DAMAGE
		var solid := piece.box
		if soft_head and part == &"head":
			# What sits on the skull is shared between bones and was left out of the measure.
			solid = solid.grow(0.03).expand(solid.get_center() + Vector3.UP * (solid.size.y * 0.5 + 0.13))
		var shape := BoxShape3D.new()
		shape.size = solid.size.max(Vector3.ONE * 0.1)
		model.follow(model.add_shape(model, Vector3.ZERO, shape, part, multiplier), piece.bone, solid.get_center())

## head, arm_l, arm_r, leg_l, leg_r or body: whichever this bone hangs from.
static func part_of(model: EnemyModel, bone: int) -> StringName:
	var roots := {}
	for part: StringName in [&"head"] + LIMBS.keys():
		roots[bone_for(model, part)] = part
	while bone >= 0:
		if roots.has(bone):
			return roots[bone]
		bone = model.skeleton.get_bone_parent(bone)
	return &"body"

static func find_bone(skeleton: Skeleton3D, names: Array) -> int:
	for want: String in names:
		# The importer adds _2 to a bone which shares its name with a mesh.
		for spelling: String in [want.to_lower(), want.to_lower() + "_2"]:
			for i in skeleton.get_bone_count():
				if skeleton.get_bone_name(i).to_lower().replace(".", "_") == spelling:
					return i
	return -1

static func bone_for(model: EnemyModel, part: StringName) -> int:
	if part == &"head":
		return find_bone(model.skeleton, [model.info.get("head_bone", "head")])
	if part == &"weak":
		return find_bone(model.skeleton, model.info.get("weak_bones", []))
	return find_bone(model.skeleton, LIMBS.get(part, [String(part)]))
