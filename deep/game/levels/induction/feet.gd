extends MultiMeshInstance3D
# Painted footprints: a yellow pair of boots along a line on the floor, left and right in turn.

const STEP := 0.62
const WIDE := 0.13
static var _sole: ArrayMesh

## Prints along `points` (this node's space). `last` leaves the walk standing with both feet together.
func walk(points: Array[Vector3], last := false) -> void:
	var at: Array[Transform3D] = []
	var left := false
	var carry := 0.0
	for i in points.size() - 1:
		var along := points[i + 1] - points[i]
		var far := along.length()
		var way := along / maxf(far, 0.001)
		var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
		while carry <= far:
			at.append(_print(points[i] + way * carry, turn, left))
			left = not left
			carry += STEP
		carry -= far
	if last and points.size() > 1:
		var way := (points[-1] - points[-2]).normalized()
		var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
		at.append(_print(points[-1], turn, true))
		at.append(_print(points[-1], turn, false))
	_lay(at)

func _print(at: Vector3, turn: Basis, left: bool) -> Transform3D:
	var side := -1.0 if left else 1.0
	return Transform3D(turn * Basis.from_scale(Vector3(side, 1, 1)), at + turn * Vector3(side * WIDE, 0.008, 0))

func _lay(at: Array[Transform3D]) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _boot()
	multimesh.instance_count = at.size()
	for i in at.size():
		multimesh.set_instance_transform(i, at[i])
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 40.0

## A right boot from below: a sole and, apart from it, a heel.
static func _boot() -> ArrayMesh:
	if _sole:
		return _sole
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for part: Array in [[Vector3(0.008, 0, -0.06), 0.052, 0.105], [Vector3(0, 0, 0.105), 0.041, 0.042]]:
		for i in 14:
			st.add_vertex(part[0])
			for k: int in [i, i + 1]:
				var a := TAU * k / 14.0
				st.add_vertex(part[0] + Vector3(sin(a) * part[1], 0, -cos(a) * part[2]))
	_sole = st.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("e0a92e")
	paint.roughness = 0.75
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sole.surface_set_material(0, paint)
	return _sole
