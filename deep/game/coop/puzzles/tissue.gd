class_name TissuePiece extends Node3D
# Living floor that answers an Ear. Runs along -Z from this node for `span` metres.
#   "bridge"  hangs like wet rope; the high note draws it level
#   "lid"     two flaps standing up across the way; the low note lets them lie down and meet
# Has no state of its own: it is wherever its ear's note puts it.

@export_enum("bridge", "lid") var kind := "bridge"
@export var span := 13.0
@export var width := 2.0
## How far the slack bridge hangs.
@export var depth := 5.0
var ears: Array[Ear] = []

## 0 useless, 1 walkable.
var firm := 0.0
var _parts: Array[AnimatableBody3D] = []
var _skin: StandardMaterial3D

func _ready() -> void:
	_skin = Build.paint("a8545e", 0.0, 0.5, 0.25).duplicate()
	if kind == "bridge":
		var n := ceili(span)
		for i in n:
			_parts.append(_slab(Vector3(width, 0.22, span / n * 1.12)))
	else:
		for i in 2:
			_parts.append(_slab(Vector3(width, 0.25, span * 0.5), Vector3(0, -0.125, -span * 0.25)))
			Build.part(self, Build.tube(0.16, 0.16, width), _skin, Vector3(0, -0.1, -span * i), Vector3(0, 0, 90)).name = "Hinge%d" % i
	_pose()

func _slab(size: Vector3, off := Vector3.ZERO) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = off
	body.add_child(shape)
	Build.part(body, Build.block(size, 0.08), _skin, off)
	add_child(body)
	return body

func note() -> String:
	return "high" if kind == "bridge" else "low"

func _physics_process(delta: float) -> void:
	var want := 0.0
	for ear in ears:
		want = maxf(want, ear.note(note()))
	var was := firm
	# Quick to answer, slow to give way.
	firm = move_toward(firm, want, delta * (2.6 if want > firm else 1.0))
	_skin.emission_energy_multiplier = 0.2 + 1.1 * firm
	if firm != was or was == 0.0 and Engine.get_physics_frames() % 60 == 0:
		_pose()

func _pose() -> void:
	if kind == "bridge":
		_stretch.call_deferred()
	if Coop.guest:
		return
	var k := smoothstep(0.0, 1.0, firm)
	if kind == "bridge":
		var n := _parts.size()
		for i in n:
			var u := (i + 0.5) / n
			var drop := depth * (1.0 - k)
			var slope := -drop * PI * cos(PI * u) / span
			_parts[i].transform = Transform3D(Basis(Vector3.RIGHT, atan(slope)), Vector3(0, -0.11 - drop * sin(PI * u), -span * u))
	else:
		# Hinged at both banks; a hand's breadth between them when flat.
		var a := deg_to_rad(82.0) * (1.0 - k)
		_parts[0].transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO)
		_parts[1].transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, a), Vector3(0, 0, -span))

## Slack, it is longer: what is seen of each piece reaches the next. What carries people stays as it is.
func _stretch() -> void:
	for part in _parts:
		(part.get_child(1) as Node3D).scale.z = 1.0 / maxf(part.basis.orthonormalized().y.y, 0.3)
