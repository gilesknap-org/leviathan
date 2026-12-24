class_name Ragdoll
# Hands a dead creature to physics when its skeleton carries PhysicalBone3D nodes.

static func start(model: EnemyModel, hit: Hit) -> bool:
	var found := model.find_children("*", "PhysicalBoneSimulator3D", true, false)
	if found.is_empty():
		return false
	var simulator: PhysicalBoneSimulator3D = found[0]
	simulator.active = true
	simulator.physical_bones_start_simulation()
	for bone: PhysicalBone3D in simulator.find_children("*", "PhysicalBone3D", true, false):
		bone.collision_layer = Layers.DEBRIS
		bone.collision_mask = Layers.WORLD
		bone.linear_velocity = model.body.velocity
		var near := 1.0 / (1.0 + bone.global_position.distance_to(hit.position) * 2.0)
		bone.apply_impulse(hit.direction * hit.force * near * bone.mass)
	return true
