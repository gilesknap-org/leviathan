class_name StepLines extends CoopPiece
# Two feed lines that must be shut together. Hold a wheel to turn it. Let them get a quarter turn apart and the relief
# valve gives both back a quarter. Each gauge shows the other line. Half way, the stiff wheel becomes the easy one.

signal shut
signal burst_

const QUARTER := 0.25
const EASY := 0.125
const STIFF := 0.07
## How fast a wheel that nobody holds creeps open again.
const CREEP := 0.075

@export var wheel_a := Transform3D(Basis.IDENTITY, Vector3(-8, 1.3, 0))
@export var wheel_b := Transform3D(Basis.IDENTITY, Vector3(8, 1.3, 0))

var a := 0.0
var b := 0.0
var locked := 0.0
var done := false
var _wheels: Array[Node3D] = []
var _needles: Array[Node3D] = []
var _handles: Array[Handle] = []
var _shown := Vector2.ZERO

func _ready() -> void:
	super()
	for i in 2:
		var post := Build.joint(self, "Post%d" % i)
		post.transform = wheel_a if i == 0 else wheel_b
		Build.part(post, Build.tube(0.18, 0.18, 1.3), Build.paint("4a5055", 0.7, 0.5), Vector3(0, -0.65, -0.3))
		Build.part(post, Build.tube(0.04, 0.04, 1.05), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 0.45, -0.17))
		Build.part(post, Build.tube(0.035, 0.035, 0.2), Build.paint("4a5055", 0.7, 0.5), Vector3(0, -0.02, -0.1), Vector3(90, 0, 0))
		var wheel := Build.joint(post, "Wheel")
		var rim := TorusMesh.new()
		rim.inner_radius = 0.36
		rim.outer_radius = 0.44
		Build.part(wheel, rim, Build.paint("a03224", 0.4, 0.5), Vector3.ZERO, Vector3(90, 0, 0))
		for k in 3:
			Build.part(wheel, Build.block(Vector3(0.78, 0.05, 0.04)), Build.paint("a03224", 0.4, 0.5), Vector3.ZERO, Vector3(0, 0, 60.0 * k))
		_wheels.append(wheel)
		var h := Handle.new()
		h.name = "Turn%d" % i
		h.verb = "to turn your wheel"
		h.position.z = 0.1
		post.add_child(h)
		_handles.append(h)
		_needles.append(_gauge(post))

## A dial from open to shut with the quarter turn behind marked: where the other line is, against yours.
func _gauge(post: Node3D) -> Node3D:
	var face := Build.joint(post, "Gauge", Vector3(0, 0.95, -0.1))
	Build.part(face, Build.tube(0.34, 0.34, 0.06, 24), Build.paint("d9d3c2", 0.0, 0.8), Vector3.ZERO, Vector3(90, 0, 0))
	for k in 5:
		var arm := Build.joint(face, "Tick%d" % k, Vector3(0, 0, 0.04), Vector3(0, 0, 120 - 60 * k))
		Build.part(arm, Build.block(Vector3(0.025, 0.08, 0.01), 0.002), Build.paint("2a2a2a"), Vector3(0, 0.27, 0))
	var needle := Build.joint(face, "Needle", Vector3(0, 0, 0.05))
	Build.part(needle, Build.block(Vector3(0.02, 0.26, 0.012), 0.002), Build.paint("a03224"), Vector3(0, 0.12, 0))
	return needle

func state() -> Variant:
	return [snappedf(a, 0.002), snappedf(b, 0.002), snappedf(locked, 0.1), done]

func take(value: Variant, now: bool) -> void:
	a = value[0]
	b = value[1]
	if value[2] > 0.0 and locked <= 0.0 and not now:
		_scream()
	locked = value[2]
	if value[3] and not done:
		done = true
		shut.emit()

func pace(first: bool) -> float:
	var half := (a if first else b) >= 0.5
	return STIFF if first == half else EASY

func run(delta: float) -> void:
	if done:
		return
	locked = maxf(locked - delta, 0.0)
	if locked <= 0.0:
		a = clampf(a + (pace(true) if hands("Turn0") else -CREEP) * delta, 0.0, 1.0)
		b = clampf(b + (pace(false) if hands("Turn1") else -CREEP) * delta, 0.0, 1.0)
		# A wheel run home holds while the other catches up.
		if absf(a - b) >= QUARTER:
			a = maxf(a - QUARTER, 0.0)
			b = maxf(b - QUARTER, 0.0)
			locked = 2.0
			_scream()
	if a >= 0.995 and b >= 0.995 or a >= 1.0 and b >= 0.97 or b >= 1.0 and a >= 0.97:
		a = 1.0
		b = 1.0
		done = true
		Sfx.play(&"power_down", global_position)
		shut.emit()

func _scream() -> void:
	burst_.emit()
	Sfx.play(&"pipe_burst", global_position, 3.0)
	Fx.shake(0.3, global_position, 25.0)
	feel(0.8, 0.8, 0.4, 30.0)
	for post in _wheels:
		Fx.burst(&"steam", post.global_position, Vector3.UP, 1.5)

func follow(delta: float) -> void:
	_shown = _shown.lerp(Vector2(a, b), 1.0 - exp(-10.0 * delta))
	_wheels[0].rotation.z = -_shown.x * TAU * 3.0
	_wheels[1].rotation.z = -_shown.y * TAU * 3.0
	_needles[0].rotation.z = deg_to_rad(120.0 - 240.0 * _shown.y)
	_needles[1].rotation.z = deg_to_rad(120.0 - 240.0 * _shown.x)
	for i in 2:
		_handles[i].enabled = not done
		var who := _handles[i].holder
		if is_instance_valid(who) and who.controlled:
			var stiff := pace(i == 0) == STIFF
			Settings.rumble(0.35 if stiff else 0.05, 0.0 if stiff else 0.15, 0.1)
