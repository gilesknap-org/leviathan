extends Node
# Whoever is set down somewhere sees from there in the same frame, without one picture from the old place and without a glide.

func run() -> Array[String]:
	var bad: Array[String] = []
	Game.new_game(Tuning.STANDARD)
	while Game.is_busy():
		await get_tree().process_frame
	Game.start_level(&"l1_station")
	await _settle()
	var level := Game.level as Level
	var player := level.player
	var home := player.global_transform
	for how: String in ["standing", "looking down, shaken and kicked", "falling"]:
		player.place(home)
		await _settle()
		match how:
			"looking down, shaken and kicked":
				player.view.pitch = -1.0
				player.view.kick(6.0, 4.0)
			"falling":
				player.global_position.y += 1.5
				player.velocity = Vector3(3.0, -14.0, 0.0)
				await get_tree().physics_frame
		# The view has had its turn in this frame by now.
		await get_tree().process_frame
		var there := Transform3D(Basis(Vector3.UP, home.basis.get_euler().y + 2.0), home.origin + Vector3(0.6, 0.0, 0.4))
		player.place(there)
		var eye := player.view.camera.global_transform
		var aside := Vector2(eye.origin.x - there.origin.x, eye.origin.z - there.origin.z).length()
		if aside > 0.1:
			bad.append("%s: the eye is %.2f m from the new place" % [how, aside])
		if absf(eye.origin.y - there.origin.y - PlayerMotor.EYE) > 0.25:
			bad.append("%s: the eye is %.2f m over the new floor" % [how, eye.origin.y - there.origin.y])
		if absf(angle_difference(eye.basis.get_euler().y, there.basis.get_euler().y)) > 0.05:
			bad.append("%s: the eye looks where it looked before" % how)
		# And it stays there: no glide from the old place in the frames that follow.
		for i in 3:
			await get_tree().process_frame
			var now := player.view.camera.global_position
			if Vector2(now.x - there.origin.x, now.z - there.origin.z).length() > 0.15:
				bad.append("%s: %d frames later the eye is somewhere else" % [how, i + 1])
				break
	Game.level.queue_free()
	await get_tree().process_frame
	return bad

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame
	while Game.is_busy():
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
