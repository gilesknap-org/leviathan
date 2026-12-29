class_name Ragdoll extends PhysicalBoneSimulator3D
# Hands a dead creature's skeleton to physics, with the last of its movement and the force of
# the blow that killed it.

const SWING := 60.0
const TWIST := 30.0

static func start(model: EnemyModel, hit: Hit) -> Ragdoll:
	var parts := BodyMap.parts(model.body.id, model.skeleton)
	if parts.size() < 3:
		return null
	model.hand_over()
	var doll := Ragdoll.new()
	model.skeleton.add_child(doll)
	for part in parts:
		doll.add_child(doll._bone(model.skeleton, part))
	doll.active = true
	doll.physical_bones_start_simulation()
	doll._push(model.body.velocity, hit)
	return doll

func _bone(skeleton: Skeleton3D, part: BodyMap.Part) -> PhysicalBone3D:
	var bone := PhysicalBone3D.new()
	var centre := part.box.get_center()
	bone.bone_name = skeleton.get_bone_name(part.bone)
	bone.body_offset = Transform3D(Basis.IDENTITY, centre)
	# The cone's axis is X; bones run along Y.
	bone.joint_offset = Transform3D(Basis(Vector3.BACK, PI * 0.5), -centre)
	if part.parent >= 0:
		bone.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		bone.set("joint_constraints/swing_span", SWING)
		bone.set("joint_constraints/twist_span", TWIST)
	var size := (part.box.size * 0.8).max(Vector3.ONE * 0.05)
	var shape := BoxShape3D.new()
	shape.size = size
	var holder := CollisionShape3D.new()
	holder.shape = shape
	bone.add_child(holder)
	bone.mass = clampf(size.x * size.y * size.z * 700.0, 0.6, 30.0)
	bone.friction = 0.7
	bone.linear_damp = 0.25
	bone.angular_damp = 1.2
	bone.collision_layer = Layers.DEBRIS
	bone.collision_mask = Layers.WORLD
	return bone

func _push(velocity: Vector3, hit: Hit) -> void:
	for bone: PhysicalBone3D in find_children("*", "PhysicalBone3D", false, false):
		var near := 1.0 / (1.0 + bone.global_position.distance_to(hit.position) * 1.6)
		bone.linear_velocity = velocity * 0.8 + hit.direction * minf(hit.force + 6.0, 14.0) * maxf(near, 0.4) * 0.7
		bone.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * hit.force * near * 0.3

## Let the body drop through the floor.
func sink() -> void:
	for bone: PhysicalBone3D in find_children("*", "PhysicalBone3D", false, false):
		bone.collision_mask = 0
		bone.linear_damp = 6.0
		bone.can_sleep = false
