class_name GardenChime extends Interactable
# Something in the Garden that answers a touch with a note. `note` counts up garden_note_1..10 (D4 E4 G4 A4 C5 D5 E5 G5 A5 C6).

signal sung(note: int)

@export var note := 1
## Mesh (by path) that lights up with it. Empty: only the ground answers.
@export var plant := ""
@export var size := 1.0

var _mesh: MeshInstance3D
var _glow := 0.0

func _ready() -> void:
	super()
	verb = "Touch"
	extra_reach = 0.6
	add_to_group(&"garden_chime")
	if plant and ResourceLoader.exists(plant):
		_mesh = MeshInstance3D.new()
		_mesh.name = "Plant"
		_mesh.mesh = load(plant)
		_mesh.scale = Vector3.ONE * size
		_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(_mesh)
		var p := Marker3D.new()
		p.name = "UsePoint"
		p.position.y = minf(_mesh.mesh.get_aabb().end.y * size * 0.75, 1.5)
		add_child(p)
		_point = p

func _use(_player: Player) -> void:
	Coop.tell(self, &"sing")

## With two, on both machines; the note goes over from the host.
func coop_told(_what: StringName, _value: Variant) -> void:
	sing()

func sing() -> void:
	var at := use_point()
	var p := Sfx.play(StringName("garden_note_%d" % clampi(note, 1, 10)), at) if not Coop.guest else null
	if p and "pitch_scale" in p:
		p.pitch_scale = 1.0
	_glow = 1.0
	sung.emit(note)
	var lv := Game.level
	if lv and lv.has_method(&"ring"):
		lv.ring(at)

func _process(delta: float) -> void:
	if _glow <= 0.0 or not _mesh:
		return
	_glow = maxf(_glow - delta * 0.7, 0.0)
	_mesh.set_instance_shader_parameter(&"struck", _glow * _glow)
