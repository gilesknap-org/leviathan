extends Staging
# She opens her eye. The lids are the level's own (CisternFinale.open_eye): a slit at 1.6 s, wide by 7 s.
# The Eye fills z = 119; the shore ends at z = 94 and the water lies at 23.

func _direct() -> void:
	pauses = {&"eye_01": 8.6, &"eye_04": 2.4, &"eye_06": 1.5, &"eye_08": 1.8, &"eye_10": 1.2}
	# The name comes up in the music's bloom, 54 s in, once this is over and she has blinked.
	tail = 3.4
	var eye: CisternEye = Game.level.get_node("Play/Eye")
	var tully := actor(TULLY, Vector3(-1.6, 23.2, 92.6), 180.0)
	tully.dim(0.42)
	var pal := other(Vector3(0.35, 23.2, 91.9), 180.0)
	if pal:
		pal.lit(false)
		act(2.4, pal.look.bind(Vector3(0.0, 34.0, 119.0)))
	# Very small, before something very large.
	shot(0.0, Vector3(-3.4, 23.75, 86.4), Vector3(-0.4, 27.0, 119), {to = Vector3(-2.9, 23.95, 88.0), look_to = Vector3(0, 34.6, 119), fov = 58.0, fov_to = 64.0})
	act(1.9, tully.play.bind(&"startled"))
	# Lit by her.
	shot(on(&"eye_02", -0.5), Vector3(0.7, 23.95, 95.6), Vector3(-1.45, 23.95, 92.6), {to = Vector3(-0.1, 24.0, 94.9), fov = 33.0, focus = 3.2})
	# What it is.
	shot(on(&"eye_04", -1.2), Vector3(-7.5, 31.5, 99.0), Vector3(-2.0, 35.5, 119), {to = Vector3(-1.0, 34.6, 102.5), look_to = Vector3(0, 34.0, 119), fov = 46.0, fov_to = 40.0})
	act(on(&"eye_05"), func() -> void: eye.create_tween().set_trans(Tween.TRANS_SINE).tween_property(eye, "pupil", 0.55, 3.0))
	# It hurts: down at the water, where she is upside down as well.
	shot(on(&"eye_06", -0.7), Vector3(6.5, 23.45, 94.6), Vector3(0.6, 26.5, 119), {to = Vector3(3.6, 23.4, 95.2), look_to = Vector3(0, 27.0, 119), fov = 66.0})
	act(on(&"eye_07"), func() -> void: eye.create_tween().set_trans(Tween.TRANS_SINE).tween_property(eye, "pupil", 0.35, 3.0))
	# The two of them and her.
	shot(on(&"eye_08", -0.8), Vector3(-4.6, 24.1, 89.2), Vector3(-0.9, 25.0, 94.5), {to = Vector3(-5.0, 25.3, 85.4), look_to = Vector3(0, 29.3, 112), fov = 48.0, fov_to = 62.0})
	act(on(&"eye_09"), tully.play.bind(&"point"))
	player_after = Transform3D(Basis(Vector3.UP, PI), Vector3(1.4, 23.25, 91.6))
