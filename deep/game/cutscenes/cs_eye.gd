extends "res://cutscenes/own_eyes.gd"
# She opens her eye. The lids are the level's own (CisternFinale.open_eye): a slit at 1.6 s, wide by 7 s.
# The Eye fills z = 119; the shore ends at z = 94 and the water lies at 23.

const SHORE := 23.2
const EYE := Vector3(0.0, 34.0, 119.0)
const MARLOW := Vector3(0.75, SHORE, 92.55)
const AMBER := Color("ffb468")
## An open hand held up: palm out, fingers up.
const OPEN := Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))

var _marlow: CoopExtra
var _hand := 0.0
## The two shafts of light over the shore are made for walking under, not for a helmet that fills the picture.
var _shafts: Array[LightFixture] = []

func _direct() -> void:
	# At 4K the dearest shots here are too dear with these two, and look the same without
	no_mirrors()
	var far_lamp := Game.level.find_child("Lantern13", true, false)
	if far_lamp:
		for l: Light3D in far_lamp.find_children("*", "OmniLight3D", true, false):
			meanwhile(l, &"shadow_enabled", false)
	pauses = {&"eye_01": 8.6, &"eye_04": 2.4, &"eye_06": 1.5, &"eye_08": 1.8, &"eye_10": 1.2}
	# The name comes up in the music's bloom, 54 s in, once this is over and she has blinked.
	tail = 3.4
	var eye: CisternEye = Game.level.get_node("Play/Eye")
	var tully := actor(TULLY, floor_at(-1.3, 92.7, SHORE), 180.0)
	tully.dim(0.5)
	var cast := both(floor_at(MARLOW.x, MARLOW.z, SHORE), 178.0, floor_at(2.3, 91.9, SHORE), 186.0)
	_marlow = cast[0]
	_marlow.suit.shaped.connect(_reach_out)
	for one: CoopExtra in cast:
		if one:
			one.lit(false)
			act(2.4 if one == _marlow else 3.1, one.look.bind(EYE))
	for one: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		if one.kind == "shaft" and Vector2(one.global_position.x - MARLOW.x, one.global_position.z - MARLOW.z).length() < 9.0:
			_shafts.append(one)
	_shade(0.5, 0.12)
	# Very small, before something very large.
	shot(0.0, Vector3(-3.4, 23.75, 86.4), Vector3(-0.4, 27.0, 119), {to = Vector3(-2.9, 23.95, 87.6), look_to = Vector3(0, 34.2, 119), fov = 58.0, fov_to = 64.0})
	act(1.9, tully.play.bind(&"startled", 0.22))
	# Lit by her.
	light(on(&"eye_02", -0.5), on(&"eye_04", -1.2), Vector3(-0.4, 26.4, 97.6), AMBER, 0.75, 7.5).light_specular = 0.25
	shot(on(&"eye_02", -0.5), Vector3(-0.9, 23.95, 96.6), Vector3(-0.3, 24.22, 92.6), {to = Vector3(-0.75, 24.05, 96.1), fov = 38.0, focus = 4.0, ease = 1.0})
	act(on(&"eye_02", 0.4), func() -> void: _marlow.look(tully.position + Vector3.UP))
	act(on(&"eye_03", -0.5), _marlow.look.bind(EYE))
	shot(on(&"eye_03", -0.35), Vector3(-0.15, 24.95, 94.25), MARLOW + Vector3(-0.05, 1.82, 0.0), {to = Vector3(-0.02, 24.96, 94.1), fov = 32.0, focus = 1.6, ease = 1.0})
	# What it is.
	shot(on(&"eye_04", -1.2), Vector3(-7.5, 31.5, 99.0), Vector3(-2.0, 35.5, 119), {to = Vector3(-1.6, 34.6, 102.0), look_to = Vector3(0, 34.0, 119), fov = 46.0, fov_to = 40.0})
	# Somebody answers.
	shot(on(&"eye_05", -0.55), Vector3(1.75, 24.25, 89.6), Vector3(0.0, 29.3, 119), {to = Vector3(1.55, 24.35, 90.0), look_to = Vector3(0.0, 29.8, 119), fov = 52.0, ease = 1.0})
	act(on(&"eye_05", -0.4), _hold_up.bind(1.0, 1.3))
	act(on(&"eye_05"), func() -> void: eye.create_tween().set_trans(Tween.TRANS_SINE).tween_property(eye, "pupil", 0.55, 3.0))
	# It hurts: down at the water, where she is upside down as well.
	shot(on(&"eye_06", -0.7), Vector3(6.5, 23.45, 94.6), Vector3(0.6, 26.5, 119), {to = Vector3(3.6, 23.4, 95.2), look_to = Vector3(0, 27.0, 119), fov = 66.0})
	act(on(&"eye_06", 0.5), _hold_up.bind(0.0, 0.8))
	# Marlow knows about that.
	light(on(&"eye_07", -0.4), on(&"eye_08", -0.8), Vector3(-0.6, 26.0, 97.0), AMBER, 0.8, 6.5).light_specular = 0.25
	shot(on(&"eye_07", -0.4), Vector3(-0.35, 24.75, 94.5), MARLOW + Vector3(0.0, 1.75, 0.0), {to = Vector3(-0.2, 24.78, 94.3), fov = 34.0, focus = 1.9, ease = 1.0})
	act(on(&"eye_07"), func() -> void: eye.create_tween().set_trans(Tween.TRANS_SINE).tween_property(eye, "pupil", 0.35, 3.0))
	# The two of them and her.
	shot(on(&"eye_08", -0.8), Vector3(-3.9, 24.2, 88.6), Vector3(-0.6, 25.7, 95.5), {to = Vector3(-4.5, 24.9, 85.6), look_to = Vector3(-0.3, 27.6, 105), fov = 50.0, fov_to = 60.0, ease = 1.0})
	act(on(&"eye_08", 0.3), func() -> void: _marlow.look(tully.position + Vector3.UP))
	act(on(&"eye_09"), tully.play.bind(&"point"))
	act(on(&"eye_09", 0.8), _marlow.look.bind(EYE + Vector3(-30, -14, 0)))
	# Then so are we.
	light(on(&"eye_10", -0.4), after(&"eye_10", 1.0), Vector3(-0.4, 26.4, 97.6), AMBER, 0.75, 7.5).light_specular = 0.25
	shot(on(&"eye_10", -0.4), Vector3(-0.55, 23.75, 95.7), Vector3(-0.15, 24.5, 92.6), {to = Vector3(-0.5, 23.8, 95.35), fov = 42.0, focus = 3.4, ease = 1.0})
	act(on(&"eye_10", -0.1), _marlow.look.bind(EYE))
	var stands := Transform3D(Basis(Vector3.UP, PI), floor_at(MARLOW.x, MARLOW.z, SHORE) + Vector3.UP * 0.05)
	into_eyes(after(&"eye_10", 1.0), stands * Vector3(1.25, PlayerMotor.EYE + 0.05, 0.36), Vector3(-0.3, 29.0, 119), stands, {fov = 54.0})

func _hold_up(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_hand", to, seconds)

## The left one, so that it stands before the iris in the picture: the right hand's pose in a mirror.
func _reach_out() -> void:
	var suit := _marlow.suit
	var flip := Basis.from_scale(Vector3(-1, 1, 1))
	var right := (OPEN * suit.grip[1]).orthonormalized()
	var as_left := (flip * suit.rest("hand_r").basis.orthonormalized() * flip).inverse() * suit.rest("hand_l").basis.orthonormalized()
	suit.reach(&"arm", 0, Vector3(-0.46, 1.66, -0.4), Vector3(-0.6, -1.0, 0.1), _hand)
	suit.hold(0, flip * right * flip * as_left * suit.grip[0].inverse(), _hand, false)

func _shade(share: float, gleam: float) -> void:
	for one in _shafts:
		if is_instance_valid(one):
			one.base_energy *= share
			one.light.light_specular = gleam

func _settle() -> void:
	_shade(2.0, 0.8)
