extends Node

# A crowded view, one attack, and a level change. No wall-clock threshold in
# CI. The film harness measures real milliseconds between skeleton modifiers.
func run() -> Array[String]:
	var bad: Array[String] = []
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 1.4, 3)
	camera.make_current()
	var crowd: Array[Enemy] = []
	var old: int = Settings.values.quality
	Settings.values.quality = 2
	for i in 15:
		var e := Host.new()
		e.position = Vector3((i % 5 - 2) * 0.8, 0, -1.3 * (i / 5))
		add_child(e)
		e.set_physics_process(false)
		if not e.model._ground:
			e.model._fit()
		e.model.move(0.7, 0.016)
		crowd.append(e)
	var queue := crowd[0].model._ground.budget
	var turns := PackedInt32Array()
	turns.resize(crowd.size())
	for frame in 60:
		await get_tree().physics_frame
		var served := 0
		for i in crowd.size():
			var pose := crowd[i].model._ground
			if pose.budget != queue:
				bad.append("budget not shared")
			if pose._served == queue.frame and queue.frame >= 0:
				turns[i] += 1
				served += 1
		if frame > 3 and served > 3:
			bad.append("too many admitted at once")
			break
	if turns.has(0):
		bad.append("starvation in pack %s" % str(turns))
	var first := crowd[0].model
	first.play_attack(&"attack_a", 0.4)
	first._ground._process_modification_with_delta(0.016)
	if first._posed or first._ground._share:
		bad.append("cached pose applied during attack")
	for e in crowd:
		e.free()
	if queue.waiting:
		bad.append("freed rig in waiting list")
	camera.free()
	Settings.values.quality = old
	return bad
