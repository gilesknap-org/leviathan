extends Staging
# Dr Vance, found. She sits against the wall as if she were only listening to it, and we are gentle with her; then the
# voice we have followed all this way comes, and it is not hers and it is not the radio. She faces +x with her palm on
# the wall; the wall proper, the one that answers, is the membrane beyond her. The level makes the sound and the ring.

const HEAD := Vector3(29.94, 34.24, 33.88)
const PALM := Vector3(30.26, 34.34, 33.95)
const FORK := Vector3(31.02, 33.6, 33.5)
const WALL := Vector3(27.9, 35.0, 35.3)

var _hand: OmniLight3D
var _hand_was := 0.0
var _threads: Node3D
var _fork: Node3D
var _fork_yaw := 0.0

func _direct() -> void:
	pauses = {&"lab_01": 4.4, &"lab_03": 1.5, &"lab_04": 2.0, &"lab_06": 0.9, &"lab_07": 3.4, &"lab_08": 2.2}
	tail = 2.8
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
	var tully := actor(TULLY, _floor(31.75, 32.15), 134.0)
	tully.settle_into(&"sad", 0.0)
	tully.hide()
	# The other one hangs back where they came in, and has put the lamp out.
	var pal := other(_floor(31.1, 31.35), 156.0)
	if pal:
		pal.lit(false)
		pal.look(HEAD)
	# The kit's figure has a hand and a back worth looking at, and a face that is better soft
	var herself := ResourceLoader.exists(CisternVance.HERSELF)
	# Somebody listening at a wall. Marlow stops, and comes down to her height.
	shot(0.0, Vector3(28.1, 35.2, 31.2), Vector3(30.15, 34.3, 33.9), {to = Vector3(28.85, 34.45, 32.35), look_to = Vector3(30.05, 34.1, 33.9), fov = 44.0, fov_to = 38.0, ease = -1.6})
	# How long: the fork she put down, turned to be read, and her behind it; then, once she is finished, her face.
	var near := {to = Vector3(31.62, 33.76, 32.95), fov = 40.0, fov_to = 37.0, focus = 0.85, near_soft = true}
	if herself:
		near.merge({to = Vector3(31.2, 34.12, 33.05), look_to = HEAD + Vector3(0.1, 0.0, 0), ease = -2.4}, true)
	shot(on(&"lab_02", -0.5), Vector3(31.8, 33.64, 32.9), Vector3(30.35, 34.0, 33.75), near)
	act(on(&"lab_02", -0.5), _turn_fork.bind(deg_to_rad(-52.0)))
	if herself:
		act(on(&"lab_03", -1.4), func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(v: float) -> void: near.focus = v, 0.85, 1.6, 1.8))
	# Tully works it out. She is between us and him.
	shot(on(&"lab_04", -0.6), Vector3(28.65, 34.5, 34.05), Vector3(30.9, 34.3, 32.6), {to = Vector3(28.85, 34.52, 33.75), look_to = Vector3(31.4, 34.38, 32.3), fov = 38.0, fov_to = 32.0})
	act(on(&"lab_04", -0.6), func() -> void:
		_turn_fork(_fork_yaw)
		tully.show())
	act(on(&"lab_04", -0.2), tully.settle_into.bind(&"idle"))
	# Over her shoulder, her hand; and the wall under it, which goes on without her.
	shot(on(&"lab_07", -1.9), Vector3(29.55, 34.78, 32.95), PALM + Vector3(-0.04, 0.0, -0.1), {to = Vector3(30.0, 34.95, 31.8), look_to = WALL, fov = 40.0, fov_to = 56.0, ease = -2.2})
	act(on(&"lab_07"), _answer)
	# Where Marlow stands.
	player_after = Transform3D(Basis(Vector3.UP, PI), _floor(30.1, 31.2))
	var eyes: Vector3 = player_after.origin + Vector3.UP * 1.85
	shot(on(&"lab_08", -0.9), eyes + Vector3(0.1, -0.1, -0.6), Vector3(29.3, 34.5, 34.6), {to = eyes, look_to = Vector3(30.05, eyes.y - 0.25, 36.0), fov = 56.0, fov_to = 63.0})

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
