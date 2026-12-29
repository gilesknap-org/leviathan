extends Node

func run() -> Array[String]:
	var bad: Array[String] = []
	var e := Host.new()
	e.model.look = -1
	add_child(e)
	e.set_physics_process(false)
	var model := e.model
	if not model._ground:
		model._fit()
	var sk := model.skeleton
	if model._motion._loose.is_empty():
		bad.append("no loose bones found")
	var arm := model.part_node(&"arm_l")
	var hit := Hit.make(15.0, &"rivet", null, arm.global_position + Vector3.UP * 0.08, Vector3.RIGHT)
	hit.part = &"arm_l"
	model._motion._near = true
	model.jolt(hit)
	if model._motion._kick.is_zero_approx() or RigHitboxes.part_of(model, model._motion._flinch) != hit.part:
		bad.append("wrong arm reacted")
	var bone := model.near_bone(hit)
	var before := sk.get_bone_global_pose(bone)
	var after := before
	after.basis = Basis(Vector3.RIGHT, 0.1) * after.basis
	model.pose_bone(bone, after)
	sk.set_bone_global_pose(bone, before)
	e.alive = false
	model.disable_hitboxes()
	var doll := Ragdoll.start(model, hit)
	if not doll or not sk.get_bone_global_pose(bone).is_equal_approx(after):
		bad.append("ragdoll dropped the last rendered pose")
	e.free()
	return bad
