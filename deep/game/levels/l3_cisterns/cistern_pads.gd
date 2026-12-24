class_name CisternPads extends MultiMeshInstance3D
# The small caps afloat on one pool. They ride the tide (group "tidal") and slide aside for a swimmer.

## Four numbers each: x, z, radius, colour.
@export var rows := PackedFloat32Array()

static var _cap: ArrayMesh
static var _skin: ShaderMaterial

func _ready() -> void:
	if not _cap:
		_cap = CisternRaft.cap_mesh(1.0, 36)
		_skin = ShaderMaterial.new()
		_skin.shader = load("res://levels/l3_cisterns/pads.gdshader")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _cap
	many.instance_count = rows.size() / 4
	for k in many.instance_count:
		var i := k * 4
		var r := rows[i + 2]
		var turn := Basis(Vector3.UP, rows[i] * 5.0 + rows[i + 1])
		many.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * r), Vector3(rows[i], 0.02, rows[i + 1])))
		many.set_instance_custom_data(k, Color(rows[i + 3], fposmod(rows[i] * 1.7, 1.0), r, 0.0))
	multimesh = many
	material_override = _skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 1.0
