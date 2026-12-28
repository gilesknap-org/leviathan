class_name GardenShy extends Interactable
# A flower that shuts when it is touched or hurried past, and opens again once it has thought about it. Walk softly and it stays open.

var kind := "bloom_a"
var size := 1.0
## Which way is up where it grows, for whoever sets it down.
var ground := Vector3.UP
var _mesh: MeshInstance3D
var _shut := 0.0
var _afraid := 0.0
var _wait := randf() * 0.2
var _was := false

func _ready() -> void:
	super()
	verb = "Touch"
	_mesh = GardenLife.mesh_of(kind)
	# The low ones lie as the ground does, the others stand up from it; all go a little way into it
	var up := basis.inverse() * Vector3.UP.slerp(ground, 0.9 if kind == "star" else 0.3)
	_mesh.basis = Basis(Quaternion(Vector3.UP, up))
	_mesh.position.y = -0.05 * size
	_mesh.scale = Vector3.ONE * size
	add_child(_mesh)
	var p := Marker3D.new()
	p.name = "UsePoint"
	p.position.y = minf(_mesh.mesh.get_aabb().end.y * size * 0.7, 1.4)
	add_child(p)
	_point = p

## Touched by one, it shuts for both.
func _use(_player: Player) -> void:
	Coop.tell(self, &"touched")

func coop_told(_what: StringName, _value: Variant) -> void:
	_afraid = 4.5

func _process(delta: float) -> void:
	_wait -= delta
	_afraid = maxf(_afraid - delta, 0.0)
	if _wait <= 0.0:
		_wait = 0.15
		for who in Coop.players():
			var gap := (who.global_position - global_position).length()
			var pace := Vector2(who.velocity.x, who.velocity.z).length()
			if gap < (2.6 if pace > 3.0 else 0.75) * maxf(size, 0.8):
				_afraid = maxf(_afraid, 2.2)
	var want := 1.0 if _afraid > 0.0 else 0.0
	if _shut == want:
		return
	# Each machine sees for itself who hurries past; what the host plays is heard on both
	if Coop.guest:
		pass
	elif want > 0.0 and not _was:
		Sfx.play(&"garden_fold", global_position + Vector3.UP * 0.5, -4.0)
	elif want == 0.0 and _was:
		Sfx.play(&"garden_open", global_position + Vector3.UP * 0.5, -8.0)
	_was = want > 0.0
	_shut = move_toward(_shut, want, delta * (4.5 if want > 0.0 else 0.45))
	_mesh.set_instance_shader_parameter(&"folded", smoothstep(0.0, 1.0, _shut))
	_mesh.scale = Vector3(1, 1.0 - 0.28 * _shut, 1) * size
