extends Node3D
# Happy Haldie in fibreglass, as he stood in every canteen: the Heights' mascot at a man's height, in one pose. Put together
# the way HeightsHaldieModel does it. Faces -Z.

const HIPS := 1.02
## Turn of the left arm, left forearm, right arm, right forearm, then the lean of the body, in degrees.
const POSES := {
	wave = [Vector3(6, 0, -30), Vector3(40, 0, 0), Vector3(0, 0, 150), Vector3(20, 0, 0), Vector3(0, 0, -3)],
	here = [Vector3(10, 0, -48), Vector3(35, 0, 78), Vector3(35, 0, 72), Vector3(10, 0, 28), Vector3(0, 0, -5)],
	cheer = [Vector3(0, 0, -150), Vector3(0, 0, 0), Vector3(0, 0, 150), Vector3(0, 0, 0), Vector3(4, 0, 0)],
	shrug = [Vector3(20, 0, -62), Vector3(0, 0, -50), Vector3(20, 0, 62), Vector3(0, 0, 50), Vector3(0, 0, 8)],
	point = [Vector3(6, 0, -30), Vector3(50, 0, 0), Vector3(0, 0, 92), Vector3(0, 0, 0), Vector3(0, 0, 4)],
}

var pose := &"wave"
## Sways and spins, for the one with a motor.
var runs := false
var _torso: Node3D
var _drill: Node3D
var _arms: Array[Node3D] = []
var _clock := 0.0
var _joy := 0.0
static var _parts := preload("res://levels/heights/haldie_parts.gd").new()

func _ready() -> void:
	var p: Array = POSES[pose]
	_torso = _part("body", self, Vector3(0, HIPS, 0))
	_torso.rotation_degrees = p[4]
	_drill = _part("drill", _torso, Vector3(0, 1.92, 0))
	_part("jaw", _torso, Vector3(0, 0.47, 0))
	_part("bow", _torso, Vector3(0, 0.36, -1.0))
	_part("hatch", _torso, Vector3(-0.43, 0.9, 1.02))
	for i in 2:
		var s := i * 2.0 - 1.0
		var eye := _part("eye", _torso, Vector3(s * 0.34, 1.3, -0.88))
		eye.rotation.y = -s * 0.32
		_part("pupil", eye, Vector3(0, -0.03, -0.15))
		_part("lid", eye, Vector3(0, 0.27, -0.12))
		var arm := _part("arm", _torso, Vector3(s * 1.08, 1.35, 0))
		arm.rotation_degrees = p[i * 2]
		_arms.append(arm)
		var fore := _part("arm", arm, Vector3(0, -0.66, 0))
		fore.rotation_degrees = p[i * 2 + 1]
		_part("glove", fore, Vector3(0, -0.7, 0)).scale.x = s
		_part("boot", _part("leg", self, Vector3(s * 0.42, HIPS, 0)), Vector3(0, -0.88, 0))
	set_process(runs)

func _part(id: String, to: Node3D, at: Vector3) -> Node3D:
	return _parts.part("h_" + id, to, at, 60.0)

## Both arms up, and round and round.
func cheer() -> void:
	_joy = 5.0

func _process(delta: float) -> void:
	_clock += delta
	_joy = maxf(_joy - delta, 0.0)
	var glad := minf(_joy, 1.0)
	_drill.rotation.y -= (0.7 + 12.0 * glad) * delta
	_torso.rotation.z = sin(_clock * (1.3 + 5.0 * glad)) * (0.03 + 0.1 * glad)
	for i in 2:
		var s := i * 2.0 - 1.0
		var rest := deg_to_rad((POSES[pose][i * 2] as Vector3).z)
		_arms[i].rotation.z = lerpf(_arms[i].rotation.z, lerpf(rest + sin(_clock * 2.6) * 0.12, s * (2.6 + sin(_clock * 11.0) * 0.2), glad), 1.0 - exp(-10.0 * delta))
