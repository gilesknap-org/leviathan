class_name PressureDial extends Node3D
# A round gauge, 0 to 8, with a needle that overshoots. The wanted mark is a raised brass notch with a pointer
# outside the rim, so it can be read without colour. Faces +Z, origin at the middle of its back.

const SWEEP := 270.0

@export var radius := 0.24
@export var wanted := -1.0
@export var title := ""

var reading := 0.0
var _seen := 0.0
var _speed := 0.0
var _needle := Node3D.new()
var _face: StandardMaterial3D

static func _angle(value: float) -> float:
	return deg_to_rad(225.0 - value / 8.0 * SWEEP)

func _ready() -> void:
	var r := radius
	var up := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	var m := Mold.new()
	m.lathe("brass", [Vector2(0, 0), Vector2(r * 1.06, 0), Vector2(r * 1.14, r * 0.08), Vector2(r * 1.14, r * 0.3), Vector2(r * 1.08, r * 0.38), Vector2(r, r * 0.36), Vector2(r * 0.98, r * 0.22)], up, 36)
	for v in 9:
		var d := Vector2.from_angle(_angle(v))
		m.block("steel_dark", Vector3(0.007, r * (0.16 if v % 2 == 0 else 0.1), 0.003), Transform3D(Basis(Vector3.BACK, _angle(v) - PI * 0.5), Vector3(d.x, d.y, 0) * r * 0.86 + Vector3.BACK * r * 0.235), 0.0)
	if wanted >= 0.0:
		var d := Vector2.from_angle(_angle(wanted))
		var at := Transform3D(Basis(Vector3.BACK, _angle(wanted) + PI * 0.5), Vector3(d.x, d.y, 0) * r * 1.27 + Vector3.BACK * r * 0.24)
		m.plate("paint_red", PackedVector2Array([Vector2(-r * 0.15, -r * 0.12), Vector2(r * 0.15, -r * 0.12), Vector2(0, r * 0.16)]), r * 0.12, at, 0.004)
	m.build(self, "Case")
	_face = StandardMaterial3D.new()
	_face.albedo_color = Color("e9e1c8")
	_face.roughness = 0.6
	_face.emission_enabled = true
	_face.emission = Color("ffdf9a")
	_face.emission_energy_multiplier = 0.12
	var f := Mold.new()
	f.plate("", Mold.disc(r, 40), 0.002, Vector3(0, 0, r * 0.22))
	if wanted >= 0.0:
		# The wedge that is right.
		var wedge := PackedVector2Array([])
		for i in 9:
			wedge.append(Vector2.from_angle(_angle(wanted - 0.55 + 1.1 * i / 8.0)) * r * 0.94)
		for i in 9:
			wedge.append(Vector2.from_angle(_angle(wanted + 0.55 - 1.1 * i / 8.0)) * r * 0.5)
		f.plate("wedge", wedge, 0.002, Vector3(0, 0, r * 0.226))
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("d79a3c")
	amber.roughness = 0.7
	f.build(self, "Face", {"": _face, "wedge": amber})
	for v: int in [0, 2, 4, 6, 8]:
		var d := Vector2.from_angle(_angle(v)) * r * 0.62
		Shell.letters(self, str(v), r * 0.17, Vector3(d.x, d.y, r * 0.245))
	if title:
		Shell.letters(self, title, r * 0.1, Vector3(0, -r * 0.5, r * 0.245))
	_needle.position.z = r * 0.3
	add_child(_needle)
	var n := Mold.new()
	n.plate("paint_red", PackedVector2Array([Vector2(-r * 0.05, -r * 0.2), Vector2(r * 0.05, -r * 0.2), Vector2(0.002, r * 0.8), Vector2(-0.002, r * 0.8)]), 0.004, Vector3.ZERO)
	n.drum("brass", r * 0.09, r * 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 16)
	n.build(_needle, "Needle")
	_turn()

func _turn() -> void:
	_needle.rotation.z = _angle(_seen) - PI * 0.5

func show_now(value: float) -> void:
	reading = value
	_seen = value
	_speed = 0.0
	_turn()

func _process(delta: float) -> void:
	var s := Spring.settle(_seen - reading, _speed, 60.0, 7.0, delta)
	var tremble := reading * 0.004 * sin(Time.get_ticks_msec() * 0.04)
	_seen = reading + s[0]
	_speed = s[1]
	_turn()
	_needle.rotation.z += tremble

## Lit when it reads right.
func please(on: bool) -> void:
	_face.emission_energy_multiplier = 0.55 if on else 0.12
