class_name CisternMembrane extends StaticBody3D
# The wall Vance died against. Blocks the way until the fork is struck; then it draws open, and stays open.

signal opened

@export var half := Vector2(2.45, 2.8)
@export var flag := &"l3_wall_open"
## Where the rock takes over, as a share of half, in 72 directions. Measured by collar.py.
@export var rim := PackedFloat32Array()

var _mat := ShaderMaterial.new()
var _shape := CollisionShape3D.new()
var _parting := false

func _ready() -> void:
	collision_layer = Layers.WORLD
	set_meta(&"surface", &"flesh")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 96
	var h := 44
	for j in h + 1:
		for i in w + 1:
			st.set_uv(Vector2(float(i) / w, float(j) / h))
			st.add_vertex(Vector3(half.x, half.y, 0))
	for j in h:
		for i in w:
			var a := j * (w + 1) + i
			for k: int in [a, a + 1, a + w + 1, a + 1, a + w + 2, a + w + 1]:
				st.add_index(k)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.custom_aabb = AABB(Vector3(-half.x, -half.y, -1), Vector3(half.x * 2, half.y * 2, 2))
	_mat.shader = load("res://levels/l3_cisterns/membrane.gdshader")
	_mat.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	if rim.size() == 72:
		_mat.set_shader_parameter("rim", rim)
		_mat.set_shader_parameter("sunk", 0.3)
	m.material_override = _mat
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2, half.y * 2, 0.7)
	_shape.shape = box
	add_child(_shape)
	if Game.flag(flag):
		_show(1.0)
		_shape.disabled = true
	else:
		Game.flag_changed.connect(_on_flag)

## Told that it is open without having been seen to open: by somebody who has just joined.
func _on_flag(id: StringName, value: Variant) -> void:
	if id == flag and value and not _parting:
		part()

func _show(v: float) -> void:
	_mat.set_shader_parameter("open", v)

func ring() -> void:
	create_tween().tween_method(func(v: float) -> void: _mat.set_shader_parameter("ring", v), 1.0, 0.0, 6.0)

func part() -> void:
	_parting = true
	CisternSound.once("part", self, 4.0)
	var tween := create_tween()
	tween.tween_method(_show, 0.0, 0.18, 1.1).set_trans(Tween.TRANS_SINE)
	tween.tween_method(_show, 0.18, 1.0, 3.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	_shape.set_deferred(&"disabled", true)
	Game.set_flag(flag)
	opened.emit()
