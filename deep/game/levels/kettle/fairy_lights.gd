class_name FairyLights extends Node3D
# A string of little bulbs from here to `to`, hung on nails with a sag between them. Every seventh is a
# different colour, and one of them has never worked. Follows a power circuit like a lamp does.

@export var to := Vector3(4, 0, 0)
@export var nails := 3
@export var spacing := 0.17
@export var circuit := ""

const COLORS: Array[String] = ["ffb050", "ffb050", "ffcf80", "ffb050", "ff7a3c", "ffcf80", "7fd0b8"]

var _bulbs: Array[StandardMaterial3D] = []
var _clock := 0.0
var _level := 0.0
var _lights: Array[OmniLight3D] = []

func _ready() -> void:
	var points := PackedVector3Array()
	var spans := maxi(nails - 1, 1)
	for s in spans:
		var a := to * (float(s) / spans)
		var b := to * (float(s + 1) / spans)
		var sag := a.distance_to(b) * 0.075
		for i in 12:
			var t := i / 12.0
			points.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	points.append(to)
	var wire := Build.paint("1d1a17", 0.0, 0.7)
	for i in points.size() - 1:
		_between(points[i], points[i + 1], wire)
	var sets := {}
	var length := to.length()
	var count := int(length / spacing)
	for i in count:
		var t := (i + 0.5) / count * (points.size() - 1)
		var at := points[int(t)].lerp(points[int(t) + 1], fposmod(t, 1.0)) + Vector3.DOWN * 0.028
		var dead := i == count / 3
		var key := 99 if dead else i % COLORS.size()
		if not sets.has(key):
			sets[key] = [] as Array[Vector3]
		sets[key].append(at)
	for key: int in sets:
		var m: StandardMaterial3D = Build.paint("3a332c" if key == 99 else COLORS[key], 0.0, 0.3, 0.0 if key == 99 else 3.0).duplicate()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Build.ball(Vector3(0.022, 0.034, 0.022))
		mm.instance_count = sets[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, sets[key][i]))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		if key != 99:
			_bulbs.append(m)
	for i in maxi(int(length / 2.6), 1):
		var o := OmniLight3D.new()
		o.light_color = Color("ffae5c")
		o.omni_range = 2.4
		o.omni_attenuation = 1.5
		o.light_specular = 0.2
		o.position = to * ((i + 0.5) / maxi(int(length / 2.6), 1)) + Vector3.DOWN * 0.18
		add_child(o)
		_lights.append(o)

func _between(a: Vector3, b: Vector3, m: Material) -> void:
	var wire := Build.part(self, Build.tube(0.0025, 0.0025, a.distance_to(b), 4), m, (a + b) * 0.5)
	wire.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	_clock += delta
	var on := not circuit or (WorldFx.current and WorldFx.current.has_power(circuit))
	_level = move_toward(_level, 1.0 if on else 0.0, delta * 2.0)
	for i in _bulbs.size():
		_bulbs[i].emission_energy_multiplier = _level * (3.0 + 0.5 * sin(_clock * 1.7 + i * 2.1))
	for o in _lights:
		o.light_energy = 0.42 * _level
		o.visible = _level > 0.01
