class_name PartyLights extends Node3D
# A biscuit tin with holes in it, turning in front of a lamp. Dots of colour drift round the snug while
# the jukebox plays.

const COLORS: Array[String] = ["ff6a3a", "ffc24a", "ff4a6a", "ffa24a", "4ac8b0"]

var amount := 0.0
var wanted := 0.0

var _drum: Node3D
var _spots: Array[SpotLight3D] = []

func _ready() -> void:
	_drum = Build.joint(self, "drum", Vector3.ZERO)
	Build.part(_drum, Build.tube(0.11, 0.11, 0.13, 24), Build.paint("a88443", 0.9, 0.35))
	for i in COLORS.size():
		var turn := TAU * i / COLORS.size()
		var s := SpotLight3D.new()
		s.light_color = Color(COLORS[i])
		s.spot_range = 6.0
		s.spot_angle = 11.0
		s.spot_angle_attenuation = 2.0
		s.light_energy = 0.0
		s.light_volumetric_fog_energy = 0.4
		s.light_specular = 0.2
		s.rotation = Vector3(deg_to_rad(-34 - (i % 3) * 11), turn, 0)
		_drum.add_child(s)
		_spots.append(s)
		Build.part(_drum, Build.ball(Vector3.ONE * 0.028), Build.paint(COLORS[i], 0.0, 0.3, 2.5), Vector3(-sin(turn), 0, -cos(turn)) * 0.108)

func _process(delta: float) -> void:
	amount = move_toward(amount, wanted, delta * 0.8)
	_drum.rotate_y(delta * 0.32)
	for s in _spots:
		s.light_energy = 5.0 * amount
		s.visible = amount > 0.01
