extends Staging
# The arches, seen as nobody down here has seen them: all at once. Tully has counted them and is content; the
# camera is not. Nobody says what they look like.
# Twelve pairs ring the Bore from y 15 down to -39, the thirteenth is at -45; the shaft under the lift floor is 8 m across.

var _lift: WorkingsLift
var _player: Player

func _init() -> void:
	pauses = {&"lift_01": 3.6, &"lift_02": 0.9, &"lift_03": 0.6, &"lift_04": 0.8, &"lift_05": 3.0}
	tail = 6.5

func _direct() -> void:
	_lift = Game.level.get_node("Play/Lift")
	_player = get_tree().get_first_node_in_group(&"player")
	var eye := _player.view.camera
	var tully := actor(TULLY, Vector3(-1.35, 0, -0.5), 82.0, &"tully", _lift)
	var pal := other(Vector3(-2.22, 0, -0.35), 90.0, &"lookout", _lift)
	if pal:
		pal.look(Vector3(-9.0, 5.0, -7.0))
		act(on(&"lift_05", -1.5), pal.look.bind(Vector3(-4.0, -4.0, -4.0)))
	var work := lamp(Vector3(0.6, 2.75, 0.3), Color("ffd2a0"), 3.2, 15.0, _lift, true)
	work.omni_attenuation = 0.8
	var here := _lift.global_transform.affine_inverse()
	var from := here * eye.global_position
	var ahead := here.basis * -eye.global_basis.z
	# At its own pace it would be down before the talk is half done.
	_lift.speed = 1.4
	# The way they came, closing overhead.
	shot(0.0, from, from + ahead * 8.0, {to = Vector3(0.5, 1.6, 1.4), look_to = Vector3(-0.3, 9.0, -1.2), ride = _lift, fov = eye.fov, fov_to = 60.0, ease = -2.0})
	# A temple, says Halden.
	shot(on(&"lift_01", -0.5), Vector3(9.4, -25.0, 7.4), Vector3(-6.0, -13.0, -13.0), {to = Vector3(8.8, -20.5, 7.8), look_to = Vector3(-6.0, -4.0, -13.0), fov = 60.0})
	# One pair goes by, and another.
	shot(on(&"lift_02", -0.4), Vector3(2.0, 1.55, 1.7), Vector3(-2.6, 1.25, -1.1), {to = Vector3(1.7, 1.5, 1.5), ride = _lift, fov = 50.0})
	act(on(&"lift_02", -0.4), _hold_lift.bind(-39.3, 1.05))
	act(on(&"lift_02", 2.0), tully.play.bind(&"idle_look"))
	# Tully likes counting.
	shot(on(&"lift_03", -0.15), Vector3(-0.1, 1.05, 0.95), Vector3(-1.2, 1.0, -0.3), {to = Vector3(-0.2, 1.06, 0.8), ride = _lift, fov = 36.0})
	act(on(&"lift_03", -0.15), func() -> void: tully.rotation_degrees.y = 170.0)
	act(after(&"lift_04", 1.1), tully.play.bind(&"idle_look"))
	# All of them.
	shot(on(&"lift_05", -1.5), Vector3(0.0, 11.5, -13.2), Vector3(0.0, -36.0, 1.5), {to = Vector3(0.0, 4.0, -12.6), look_to = Vector3(0.0, -36.0, 0.5), fov = 64.0, fov_to = 58.0, ease = 1.0})
	act(on(&"lift_05", -1.5), _hold_lift.bind(-45.0, 1.2))

## The lift goes at the scene's pace, not its own.
func _hold_lift(y: float, speed: float) -> void:
	_lift.position.y = y
	_lift.speed = speed
	_player.place(Transform3D(Basis(Vector3.UP, 0.6), Vector3(1.0, y + 0.05, 1.0)))

func _settle() -> void:
	# Left hanging in the dark just short of the bottom: once it stops, the level takes anybody down there for fallen.
	_hold_lift(-57.0, 0.0)
