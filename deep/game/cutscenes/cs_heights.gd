extends "res://cutscenes/own_eyes.gd"
# Out of a grey passage into a seaside that has been built, at some expense, on purpose. It is lovely; the sun is on a rail.
# The promenade runs from the turnstile (x = 59) west to the big wheel (x = -42). The wheel's height board (sign "height")
# faces +Z at (-38.3, 4.9) and is 0.9 m wide, from 0.1 to 1.8 m up. Its small print is the end of the joke.

const GATE := Vector3(55.6, 0, 0.35)
## Where the paving ends and the sand begins, between the fortune teller and the helter-skelter: deck chairs, and a painted horizon.
const SHORE := Vector3(53.3, 0, 8.7)
## Where the sun stands on its rail when you come in.
const NOON: float = HeightsSky.TIMES[HeightsSky.NOON].u
const BOARD := Vector3(-38.3, 0, 4.9)
const WHEEL := Vector3(-42, 14, 0)

func _direct() -> void:
	pauses = {&"hgt_01": 3.3, &"hgt_02": 1.6, &"hgt_03": 5.1}
	tail = 6.0
	var sun := HeightsSky.rail(NOON)
	# The look before the thing looked at: Tully at a run, Marlow at a walk, and both stop dead.
	var tully := actor(TULLY, Vector3(60.3, 0, 0.3), 90.0)
	var two := both(Vector3(61.65, 0, -0.38), 90.0, Vector3(62.95, 0, 0.42), 90.0)
	var marlow := two[0]
	_stroll(marlow, 0.0, Vector3(58.05, 0, -0.38))
	act(1.7, marlow.look.bind(WHEEL))
	var pal := two[1]
	if pal:
		_stroll(pal, 0.0, Vector3(59.05, 0, 0.42))
		act(2.2, pal.look.bind(sun))
	shot(0.0, Vector3(53.5, 0.72, 1.15), Vector3(57.6, 1.32, -0.05), {to = Vector3(53.95, 0.72, 1.0), look_to = Vector3(57.6, 1.42, -0.05), fov = 38.0, focus = 3.9})
	tully.play(&"run", 0.0)
	tully.player.advance(0.1)
	act(0.0, tully.walk.bind(PackedVector3Array([Vector3(57.65, 0, 0.35), Vector3(57.0, 0, 0.35)]), &"run"))
	act(1.05, tully.walk.bind(PackedVector3Array([Vector3(57.1, 0, 0.35)])))
	act(2.05, tully.play.bind(&"startled", 0.28))
	# The whole front, over their heads and out under the arch.
	var out := on(&"hgt_01", 0.4)
	shot(out, Vector3(61.2, 1.95, 1.2), Vector3(40, 0.2, -0.8), {to = Vector3(47.0, 6.8, 1.5), look_to = Vector3(-14, 6.0, 3), fov = 62.0, fov_to = 58.0, ease = -1.5})
	act(out, tully.settle_into.bind(&"idle_look", 0.0))
	# "Between eight and six." It goes along its rail in notches, and you can hear every one.
	shot(on(&"hgt_01", 4.7), Vector3(-2, 10, 3), sun + Vector3(1.5, -2.5, 0), {to = Vector3(-1.4, 10.6, 3), fov = 50.0})
	act(on(&"hgt_01", 4.7), func() -> void: _sky().now.u = NOON - 0.05)
	for i in 2:
		act(on(&"hgt_01", 5.35 + i * 0.85), _notch.bind(NOON - 0.05 + i * 0.025))
	# "They built a seaside."
	shot(on(&"hgt_02", -1.1), Vector3(1.8, 5.2, 12.6), Vector3(-27, 3.2, 28), {to = Vector3(-3.0, 6.4, 14.6), look_to = Vector3(-31, 3.8, 28), fov = 54.0, ease = 1.0})
	# "Down a mine." Marlow on the edge of the sand, and the dome with its holes above.
	var mine := on(&"hgt_02", 1.62)
	shot(mine, Vector3(51.75, 0.55, 12.1), SHORE + Vector3(0.1, 1.62, 0), {to = Vector3(52.15, 0.5, 11.75), look_to = SHORE + Vector3(0.1, 1.75, 0), fov = 42.0, focus = 3.9})
	act(mine, func() -> void:
		_put(marlow, SHORE, 188.0)
		marlow.look(SHORE + Vector3(2.0, 0.4, 14.0)))
	act(mine + 0.45, marlow.look.bind(SHORE + Vector3(-3.0, 5.6, 10.0)))
	if pal:
		act(mine, func() -> void:
			_put(pal, SHORE + Vector3(-1.15, 0, -0.55), 196.0)
			pal.look(SHORE + Vector3(-1.0, 4.8, 9.0)))
	# Tully has gone to see about the wheel.
	var ask := on(&"hgt_03", -3.4)
	var stand := BOARD + Vector3(-0.98, 0, 0.42)
	shot(ask, Vector3(-39.2, 1.1, 7.95), Vector3(-39.02, 1.2, 4.9), {to = Vector3(-39.15, 1.1, 7.7), fov = 38.0, ease = 1.0})
	act(ask, func() -> void:
		tully.position = stand + Vector3(-1.62, 0, 0.35)
		tully.rotation_degrees.y = -90.0
		tully.settle_into(&"idle", 0.0)
		tully.play(&"walk", 0.0)
		tully.walk(PackedVector3Array([stand])))
	# Round on the spot, in small steps.
	act(ask + 2.4, func() -> void:
		tully.play(&"walk", 0.2, 0.75)
		tully.create_tween().set_trans(Tween.TRANS_SINE).tween_property(tully, "rotation:y", -PI, 0.85))
	act(ask + 3.2, tully.settle_into.bind(&"idle", 0.3))
	# Then the small print.
	var small := after(&"hgt_03", 0.75)
	shot(small, Vector3(-39.15, 1.1, 7.7), Vector3(-39.02, 1.2, 4.9), {to = Vector3(-38.75, 0.92, 7.2), look_to = Vector3(-38.6, 0.72, 4.9), fov = 38.0, ease = -2.2})
	act(small + 0.5, tully.settle_into.bind(&"sad", 0.6))
	# All yours.
	var eyes := GATE + Vector3.UP * PlayerMotor.EYE
	into_eyes(after(&"hgt_03", 3.6), eyes + Vector3(1.5, -0.5, 0.35), eyes + Vector3(-10, 1.2, 0), Transform3D(Basis(Vector3.UP, PI * 0.5), GATE), {fov = 58.0, ease = -1.6})
	act(after(&"hgt_03", 3.6), func() -> void:
		tully.hide()
		marlow.hide()
		if pal:
			pal.hide())

## Along the floor at a walk, with the sound of it, coming to rest in the middle of a stride and not at the end of one.
func _stroll(who: CoopExtra, at: float, to: Vector3) -> void:
	var seconds: float = who.position.distance_to(to) / float(who.suit.info.walk.speed)
	var ahead := fposmod(0.82 - seconds, 0.5)
	who.suit.clips.playback_default_blend_time = 0.35
	who.suit.clips.play(&"walk", 0.0)
	who.suit.clips.advance(ahead)
	act(at, who.walk.bind(PackedVector3Array([to])))
	for i in int((seconds + ahead) / 0.5):
		sound(at + (i + 1) * 0.5 - ahead, &"step_concrete", who, -6.0)

func _put(who: CoopExtra, at: Vector3, yaw: float) -> void:
	who.position = at
	who.rotation_degrees.y = yaw

func _settle() -> void:
	_sky().now.u = NOON

func _sky() -> HeightsSky:
	return get_tree().get_first_node_in_group(&"heights_sky")

func _notch(from: float) -> void:
	HeightsParts.play(self, "sun_squeal", HeightsSky.rail(from), -4.0, 1.3, 160.0)
	_sky().create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_method(func(u: float) -> void: _sky().now.u = u, from, from + 0.025, 0.4)
