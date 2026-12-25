class_name PaperNote extends Node3D
# Words on something: a pinned card, a tent card, a slate, a tin sign, tape, a rubber stamp. Faces -Z.

@export_multiline var text := ""
@export var wide := 0.2
@export var high := 0.15
@export_enum("card", "tent", "slate", "sign", "painted", "tape", "stamp", "lit", "pencil") var style := "card"
## Height of capitals in millimetres. 0 fits the words to the size.
@export var points := 0

# back, ink, weight, italics, how much of the size the words may fill
const LOOKS := {
	"card": ["d9cfae", "2b2620", &"Regular", true, 0.84],
	"tent": ["e2dac0", "2b2620", &"SemiBold", false, 0.80],
	"slate": ["20292a", "e4e0d0", &"Regular", true, 0.84],
	"sign": ["c9bd98", "1f3a38", &"Heavy", false, 0.84],
	"painted": ["7a2f22", "f0cf86", &"Heavy", false, 0.80],
	"tape": ["cdbf96", "26221c", &"SemiBold", false, 0.90],
	"stamp": ["", "9c1f1a", &"Heavy", false, 0.78],
	"pencil": ["", "4a443c", &"Regular", true, 0.96],
	"lit": ["1a0e0a", "ff5a34", &"Heavy", false, 0.72],
}

var size: Vector2

func _ready() -> void:
	size = Vector2(wide, high)
	var look: Array = LOOKS[style]
	var seed_ := absi(hash(text) + int(position.x * 100.0))
	if style in ["card", "tape"]:
		rotate_object_local(Vector3.BACK, deg_to_rad((seed_ % 7) - 3.0) * (0.35 if style == "tape" else 1.0))
	if style == "tent":
		rotate_object_local(Vector3.RIGHT, deg_to_rad(14))
	var face := -0.003
	if look[0]:
		var thick := {"slate": 0.02, "sign": 0.008, "painted": 0.03, "lit": 0.06}.get(style, 0.0015) as float
		_part(Build.block(Vector3(size.x, size.y, thick), minf(thick * 0.3, 0.003)), Build.paint(look[0], 0.0, 0.92 if style != "sign" else 0.5), Vector3(0, 0, -thick * 0.5))
		face = -thick - 0.0012
		if style == "slate":
			for s: float in [-1.0, 1.0]:
				_part(Build.block(Vector3(size.x + 0.05, 0.03, 0.03), 0.004), Build.paint("6b4a2b", 0.0, 0.6), Vector3(0, s * size.y * 0.5, -0.013))
				_part(Build.block(Vector3(0.03, size.y, 0.03), 0.004), Build.paint("6b4a2b", 0.0, 0.6), Vector3(s * size.x * 0.5, 0, -0.013))
		elif style == "card":
			var pin := _part(Build.ball(Vector3.ONE * 0.011), Build.paint(["b5442f", "c98f1e", "2a4a63"][seed_ % 3], 0.0, 0.3), Vector3(0, size.y * 0.5 - 0.012, -0.006))
			pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif style == "stamp":
		_frame(Color(look[1]), face)
	_words(look, face)

func _part(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var m := Build.part(self, mesh, material, at)
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.visibility_range_end = 26.0
	return m

func _frame(ink: Color, z: float) -> void:
	var m := Build.paint(ink.to_html(false), 0.0, 0.9)
	for s: float in [-1.0, 1.0]:
		_part(Build.block(Vector3(size.x, 0.006, 0.0008), 0.0002), m, Vector3(0, s * size.y * 0.5, z))
		_part(Build.block(Vector3(0.006, size.y, 0.0008), 0.0002), m, Vector3(s * size.x * 0.5, 0, z))

func _words(look: Array, z: float) -> void:
	var l := Label3D.new()
	var font := Look.font(look[2])
	l.text = text
	l.font = font
	l.font_size = 64
	l.line_spacing = -6.0
	l.outline_size = 0
	l.modulate = Color(look[1])
	l.shaded = style != "lit"
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var lines := text.split("\n")
	var longest := 1.0
	for line in lines:
		longest = maxf(longest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
	var tall := lines.size() * (font.get_height(64) - 6.0)
	var fill: float = look[4]
	l.pixel_size = points * 0.001 / 46.0 if points > 0 else minf(size.x * fill / longest, size.y * fill / tall)
	l.position = Vector3(0, 0, z)
	l.rotation.y = PI
	l.visibility_range_end = 14.0 if size.x < 0.5 else 30.0
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(l)
