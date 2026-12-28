extends "res://cutscenes/own_eyes.gd"
# Dr Vance, found. She sits against the wall as if she were only listening to it, and we are gentle with her; then the
# voice we have followed all this way comes, and it is not hers and it is not the radio. She faces +x with her palm on
# the wall; the wall proper, the one that answers, is the membrane beyond her. The level makes the sound and the ring.

const HEAD := Vector3(29.94, 34.24, 33.88)
const PALM := Vector3(30.26, 34.34, 33.95)
const FORK := Vector3(31.02, 33.6, 33.5)
const KNEEL := Vector2(30.95, 31.9)
const TULLY_AT := Vector2(31.95, 32.35)
const WALL := Vector3(27.9, 35.0, 35.3)

var _hand: OmniLight3D
var _hand_was := 0.0
var _threads: Node3D
var _fork: Node3D
var _fork_yaw := 0.0

func _direct() -> void:
	pauses = {&"lab_01": 4.4, &"lab_03": 1.5, &"lab_04": 2.0, &"lab_06": 0.9, &"lab_07": 3.4, &"lab_08": 2.2}
	tail = 3.6
	# At 4K the dearest shots here are too dear with these two, and look the same without
	no_mirrors()
	var far_lamp := Game.level.find_child("Lantern10", true, false)
	if far_lamp:
		for l: Light3D in far_lamp.find_children("*", "OmniLight3D", true, false):
			meanwhile(l, &"shadow_enabled", false)
	_threads = Game.level.find_child("HandLight", true, false)
	_hand = _threads.find_children("*", "OmniLight3D", true, false)[0] if _threads else null
	# The rock bulges further out than her palm: bring her forward until her hand lies on it, before the threads.
	# She stays there, so that nothing moves when the scene ends
	var her: Node3D = Game.level.find_child("Vance", true, false)
	if her and _threads:
		her.position.z = minf(her.position.z, _threads.position.z + 0.03)
	_fork = Game.level.find_child("Fork", true, false)
	_fork_yaw = _fork.rotation.y if _fork else 0.0
	_hand_was = _hand.light_energy if _hand else 0.0
	var tully := actor(TULLY, _floor(TULLY_AT.x, TULLY_AT.y), 122.0)
	tully.settle_into(&"sad", 0.0)
	# Marlow comes the last two steps and goes down on one knee; the other one hangs back. Neither has the lamp on her.
	var down := _floor(KNEEL.x, KNEEL.y)
	var cast := both(_floor(31.05, 30.8), 172.0, _floor(31.95, 31.55), 140.0)
	var marlow_ := cast[0]
	for one: CoopExtra in cast:
		if one:
			one.lit(false)
			one.look(HEAD)
	marlow_.rest = &"crouch"
	act(1.1, marlow_.walk.bind(PackedVector3Array([down])))
	act(1.6, func() -> void: marlow_.suit.clips.playback_default_blend_time = 0.9)
	# The kit's figure has a hand and a back worth looking at, and a face that is better soft
	var herself := ResourceLoader.exists(CisternVance.HERSELF)
	# Somebody listening at a wall. Marlow stops, and comes down to her height.
	shot(0.0, Vector3(28.05, 35.1, 30.95), Vector3(30.35, 34.35, 33.1), {to = Vector3(28.55, 34.7, 31.6), look_to = Vector3(30.35, 34.25, 33.3), fov = 50.0, fov_to = 44.0, ease = -1.6})
	act(on(&"lab_01", -0.1), marlow_.look.bind(_floor(TULLY_AT.x, TULLY_AT.y) + Vector3.UP))
	act(on(&"lab_01", 1.0), marlow_.look.bind(HEAD))
	# How long: the fork she put down, turned to be read, and her behind it; then her face.
	var near := {to = Vector3(31.62, 33.76, 32.95), fov = 40.0, fov_to = 37.0, focus = 0.85, near_soft = true}
	if herself:
		near.merge({to = Vector3(31.2, 34.12, 33.05), look_to = HEAD + Vector3(0.1, 0.0, 0), ease = -2.0}, true)
	shot(on(&"lab_02", -0.5), Vector3(31.76, 33.74, 32.86), Vector3(30.35, 34.0, 33.75), near)
	act(on(&"lab_02", -0.5), _turn_fork.bind(deg_to_rad(-52.0)))
	if herself:
		act(on(&"lab_02", 0.1), func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(v: float) -> void: near.focus = v, 0.85, 1.6, 1.0))
	# Tully works it out, from beyond Marlow.
	var tin := _floor(TULLY_AT.x, TULLY_AT.y)
	shot(on(&"lab_04", -0.6), Vector3(29.1, 34.5, 33.45), Vector3(31.35, 34.53 if cast[1] else 34.4, 32.05), {to = Vector3(29.3, 34.48, 33.33), fov = 44.0 if cast[1] else 42.0, ease = 1.0})
	act(on(&"lab_04", -0.6), _turn_fork.bind(_fork_yaw))
	# The other one is on Marlow's free side from here on, not behind that helmet
	if cast[1]:
		act(on(&"lab_04", -0.6), func() -> void:
			cast[1].position = _floor(30.75, 30.95)
			cast[1].rotation_degrees.y = 165.0)
		# A dark suit before a dark wall: a little of the cave's light on it
		light(on(&"lab_04", -0.6), on(&"lab_07", -1.9), _floor(30.75, 30.95) + Vector3(-1.0, 1.6, 1.1), Color("9fd3e8"), 0.5, 2.6).light_specular = 0.25
	act(on(&"lab_04", -0.2), tully.settle_into.bind(&"idle"))
	act(on(&"lab_04", 0.3), marlow_.look.bind(tin + Vector3.UP))
	shot(on(&"lab_05", -0.45), Vector3(29.95, 34.45, 33.05), down + Vector3(0.02, 1.33, 0.0), {to = Vector3(30.05, 34.47, 32.95), fov = 34.0, ease = 1.0})
	shot(on(&"lab_06", -0.35), Vector3(30.35, 34.15, 33.05), tin + Vector3(0.0, 0.88, 0.0), {to = Vector3(30.65, 34.2, 32.88), look_to = tin + Vector3(0.0, 0.95, 0.0), fov = 38.0, fov_to = 34.0, focus = 1.7, ease = 1.0})
	act(after(&"lab_06", 0.3), marlow_.look.bind(PALM))
	# Over her shoulder, her hand; and the wall under it, which goes on without her.
	shot(on(&"lab_07", -1.9), Vector3(29.55, 34.78, 32.95), PALM + Vector3(-0.04, 0.0, -0.1), {to = Vector3(30.0, 34.95, 31.8), look_to = WALL, fov = 40.0, fov_to = 56.0, ease = -2.2})
	act(on(&"lab_07"), _answer)
	# The two of them, and what is not the radio.
	shot(on(&"lab_08", -1.0), Vector3(32.75, 34.6, 33.05), Vector3(30.4, 34.42, 32.75), {to = Vector3(32.45, 34.55, 33.0), fov = 44.0, ease = 1.0})
	act(on(&"lab_08", -1.0), tully.hide)
	act(on(&"lab_08", -0.5), marlow_.look.bind(WALL))
	# Marlow gets up.
	var stands := Transform3D(Basis(Vector3.UP, PI), _floor(30.75, 31.6))
	if not i_am_moss():
		# From here on it is this figure's eyes: as they rise, its own helmet must not come into view below them
		act(after(&"lab_08", 0.7), marlow_.hide)
	into_eyes(after(&"lab_08", 0.7), stands.origin + Vector3(0.05, 1.32, 0.25), Vector3(29.3, 34.5, 34.6), stands, {fov = 56.0})

## The threads round her hand brighten with the words.
func _answer() -> void:
	if not _hand:
		return
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	for beat: Array in [[3.2, 0.5], [1.2, 1.0], [2.8, 0.7], [1.0, 1.4], [3.6, 0.6], [_hand_was, 2.6]]:
		t.tween_property(_hand, "light_energy", beat[0], beat[1])

func _turn_fork(yaw: float) -> void:
	if is_instance_valid(_fork):
		_fork.rotation.y = yaw

func _settle() -> void:
	_turn_fork(_fork_yaw)
	if _hand:
		_hand.light_energy = _hand_was

func _floor(x: float, z: float) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 34.8, z), Vector3(x, 32.0, z), Layers.WORLD))
	return hit.position if hit else Vector3(x, 33.42, z)
