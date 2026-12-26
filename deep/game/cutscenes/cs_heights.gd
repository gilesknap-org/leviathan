extends Staging
# Out of a grey passage into a seaside that has been built, at some expense, on purpose. It is lovely; the sun is on a rail.
# The promenade runs from the turnstile (x = 59) west to the big wheel (x = -42). The wheel's height board (sign "height")
# faces +Z at (-38.3, 4.9) and is 0.9 m wide, from 0.1 to 1.8 m up. Its small print is the end of the joke.

const GATE := Vector3(57.4, 0, 0)
## Where the sun stands on its rail when you come in.
const NOON: float = HeightsSky.TIMES[HeightsSky.NOON].u
const BOARD := Vector3(-38.3, 0, 4.9)

func _direct() -> void:
	pauses = {&"hgt_01": 2.7, &"hgt_02": 1.5, &"hgt_03": 4.4}
	tail = 6.0
	var tully := actor(TULLY, Vector3(60.2, 0, 0.1), 90.0)
	# The other one comes in after Tully, and stays by the turnstile looking at that sun.
	var pal := other(Vector3(60.3, 0, -0.95), 90.0)
	if pal:
		act(0.6, pal.walk.bind(PackedVector3Array([Vector3(58.2, 0, -0.95)])))
		act(on(&"hgt_01", 0.4), func() -> void:
			pal.walk(PackedVector3Array())
			pal.play(&"idle")
			pal.position = Vector3(55.3, 0, -1.7)
			pal.rotation_degrees.y = 84.0
			pal.look(HeightsSky.rail(NOON)))
	# The look before the thing looked at.
	shot(0.0, Vector3(53.6, 0.75, 1.1), Vector3(57.6, 1.2, 0.0), {to = Vector3(53.9, 0.75, 1.0), fov = 38.0, focus = 3.6})
	act(0.0, tully.walk.bind(PackedVector3Array([Vector3(57.0, 0, 0.15)]), &"run"))
	act(1.75, tully.play.bind(&"startled"))
	# The whole front.
	shot(on(&"hgt_01", 0.4), Vector3(52.0, 2.6, 0.6), Vector3(0, 5.0, 3), {to = Vector3(43.0, 7.0, 1.5), look_to = Vector3(-14, 6.0, 3), fov = 66.0, fov_to = 58.0})
	# "Between eight and six." It goes along its rail in notches, and you can hear every one.
	var sun := HeightsSky.rail(NOON)
	shot(on(&"hgt_01", 4.7), Vector3(-2, 10, 3), sun + Vector3(1.5, -2.5, 0), {to = Vector3(-1.4, 10.6, 3), fov = 50.0})
	act(on(&"hgt_01", 4.7), func() -> void: _sky().now.u = NOON - 0.05)
	for i in 2:
		act(on(&"hgt_01", 5.35 + i * 0.85), _notch.bind(NOON - 0.05 + i * 0.025))
	shot(on(&"hgt_02", -1.0), Vector3(6.0, 5.6, 11.0), Vector3(-28, 3.0, 28), {to = Vector3(1.5, 6.4, 13.0), look_to = Vector3(-32, 4.0, 28), fov = 54.0})
	# Tully has gone to see about the wheel.
	var ask := on(&"hgt_03", -3.4)
	var stand := BOARD + Vector3(-0.98, 0, 0.42)
	shot(ask, Vector3(-39.15, 1.12, 7.75), Vector3(-39.0, 1.22, 4.9), {fov = 38.0})
	act(ask, func() -> void:
		tully.position = stand + Vector3(-1.5, 0, 0.35)
		tully.rotation_degrees.y = -90.0
		tully.walk(PackedVector3Array([stand])))
	act(ask + 2.35, func() -> void: tully.create_tween().set_trans(Tween.TRANS_SINE).tween_property(tully, "rotation:y", -PI, 0.45))
	# Then the small print.
	var small := after(&"hgt_03", 0.75)
	shot(small, Vector3(-39.15, 1.12, 7.75), Vector3(-39.0, 1.22, 4.9), {to = Vector3(-38.75, 0.92, 7.2), look_to = Vector3(-38.6, 0.72, 4.9), fov = 38.0, ease = -2.2})
	act(small + 0.5, tully.settle_into.bind(&"sad", 0.6))
	# All yours.
	player_after = Transform3D(Basis(Vector3.UP, PI * 0.5), GATE)
	var eyes := GATE + Vector3.UP * 1.85
	shot(after(&"hgt_03", 3.6), eyes + Vector3(0.7, -0.1, 0), eyes + Vector3(-10, 1.2, 0), {to = eyes, look_to = eyes + Vector3(-10, 0, 0), fov = 63.0, ease = -1.6})
	act(after(&"hgt_03", 3.6), tully.hide)

func _settle() -> void:
	_sky().now.u = NOON

func _sky() -> HeightsSky:
	return get_tree().get_first_node_in_group(&"heights_sky")

func _notch(from: float) -> void:
	HeightsParts.play(self, "sun_squeal", HeightsSky.rail(from), -4.0, 1.3, 160.0)
	_sky().create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_method(func(u: float) -> void: _sky().now.u = u, from, from + 0.025, 0.4)
