extends Node
# Exercise the real post-animation callback in the dummy renderer, including its
# restore step. The model normally omits cosmetic work on a headless server.

func run() -> Array[String]:
	var bad: Array[String] = []
	var target := Player.new()
	target.position = Vector3(2.5, 1.0, -2)
	add_child(target)
	target.set_physics_process(false)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1, 3)
	add_child(cam)
	cam.make_current()
	var floor_body := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 0.2, 8)
	solid.shape = box
	floor_body.add_child(solid)
	floor_body.rotation.z = 0.22
	floor_body.position.y = -0.1025
	add_child(floor_body)
	var quality: int = Settings.values.quality
	Settings.values.quality = 2
	for spec: Array in [["host", 2], ["skitter", 6], ["warden", 4], ["stalker", 4], ["spitter", 4], ["foreman", 2]]:
		var e: Enemy = load("res://enemies/%s.tscn" % spec[0]).instantiate()
		e.model.look = EnemyModel.Looks.named(&"host", "1") if spec[0] == "host" else -1
		# A second, plain copy plays the very same clip without render adjustments.
		var plain: Enemy = load("res://enemies/%s.tscn" % spec[0]).instantiate()
		plain.model.look = -1
		add_child(plain)
		plain.set_physics_process(false)
		if plain.model._ground:
			plain.model._ground.active = false
			plain.model._motion.active = false
		plain.model.move(0.0, 0.016)
		add_child(e)
		e.set_physics_process(false)
		var m := e.model
		e.senses.target = target
		e.state = Enemy.State.HUNT
		m.move(0.0, 0.016)
		if not m._ground:
			m._fit()
		var pose := m._ground
		var sk := m.skeleton
		if pose._legs.size() != spec[1]:
			bad.append("%s chains %d" % [e.id, pose._legs.size()])
		for i in 14:
			await get_tree().physics_frame
			_compare(m, plain.model, bad)
		if e.id == &"skitter":
			for spec_at: Array in [[2.3, 0.001], [2.8, 1.0 / 30], [3.1, 1.0 / 20], [-2.3, 1.0 / 15]]:
				cam.position = Vector3(0, 0, spec_at[0])
				pose._next = 0.0
				await get_tree().physics_frame
				_compare(m, plain.model, bad)
				# A physics tick can span several render frames.
				var interval: float = pose._next + pose._elapsed
				if not is_equal_approx(interval, spec_at[1]):
					bad.append("skitter at %s m solved at %s" % [spec_at[0], interval])
			cam.position = Vector3(0, 1, 3)
		if pose._up.x > -0.07:
			bad.append("%s ignored the slope" % e.id)
		if pose._head >= 0 and (pose._gaze.x > -0.04 or pose._gaze.x < -0.481 or absf(pose._gaze.y) > 0.321):
			bad.append("%s did not track within limits" % e.id)
		var root := sk.find_bone("root")
		var original := sk.get_bone_pose(root)
		m.play_attack(&"attack_a", 0.4)
		pose._process_modification_with_delta(0.016)
		if sk.get_bone_pose(root) != original or pose._share != 0.0:
			bad.append("%s modified attack" % e.id)
		plain.model.play_attack(&"attack_a", 0.4)
		for i in 26:
			await get_tree().physics_frame
			_compare(m, plain.model, bad)
		plain.free()
		m._action = &""
		Settings.values.quality = 0
		pose._process_modification_with_delta(0.016)
		if pose._share or m._posed:
			bad.append("%s still posing on Low" % e.id)
		Settings.values.quality = 2
		e.free()
	Settings.values.quality = quality
	return bad

# Sample at the point gameplay actually reads the skeleton. Cover the retimed
# contact and the frame after it, with the rendered creature looking up a slope.
func _compare(adjusted: EnemyModel, plain: EnemyModel, bad: Array[String]) -> void:
	adjusted.move(0.0, 1.0 / 60.0)
	plain.move(0.0, 1.0 / 60.0)
	for i in adjusted.hitboxes.size():
		var box := adjusted.hitboxes[i]
		if not box.global_transform.is_equal_approx(plain.hitboxes[i].global_transform):
			var error := "%s render correction moved %s" % [adjusted.body.id, box.part]
			if not bad.has(error):
				bad.append(error)
