extends Staging
# Out of a grey passage into a seaside. The promenade runs from the turnstile (x = 59) west to the big
# wheel (x = -42), whose height board (sign "height" in the level) faces -Z at x = -38.3.

func _direct() -> void:
	pauses = {&"hgt_01": 2.6, &"hgt_02": 1.6, &"hgt_03": 2.3}
	tail = 2.6
	var tully := actor(TULLY, Vector3(55.4, 0, 0.5), 90.0)
	# From the staff passage towards the light.
	shot(0.0, Vector3(66.5, 1.6, 0.1), Vector3(20, 3.6, 1), {to = Vector3(60.6, 1.7, 0.1), fov = 60.0, ease = 1.0})
	# The whole front, with its sun.
	shot(on(&"hgt_01", 0.6), Vector3(52.0, 2.6, 0.6), Vector3(0, 5.0, 3), {to = Vector3(42.0, 7.2, 1.5), look_to = Vector3(-14, 6.0, 3), fov = 66.0, fov_to = 58.0})
	shot(on(&"hgt_02", -0.9), Vector3(6.0, 5.6, 11.0), Vector3(-28, 3.0, 28), {to = Vector3(1.5, 6.4, 13.0), look_to = Vector3(-32, 4.0, 28), fov = 54.0})
	# What the wheel asks of its guests.
	shot(on(&"hgt_03", -1.7), Vector3(-37.9, 1.2, 2.5), Vector3(-38.3, 1.02, 4.9), {to = Vector3(-38.0, 1.15, 2.8), fov = 44.0})
	# And who is asking.
	shot(on(&"hgt_03", -0.1), Vector3(53.3, 0.92, -0.1), Vector3(55.4, 0.98, 0.5), {to = Vector3(53.5, 0.92, -0.05), fov = 40.0, focus = 2.1})
	act(after(&"hgt_03", 0.15), tully.play.bind(&"sad"))
	shot(after(&"hgt_03", 0.7), Vector3(58.2, 1.35, 1.35), Vector3(20, 4.2, 0.2), {to = Vector3(58.6, 1.5, 1.5), fov = 38.0})
