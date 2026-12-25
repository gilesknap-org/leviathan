extends Node3D
# The starboard windscreen is raked 30 cm from floor to roof. The cracks live just
# inside the glass so they share its perspective and the outside wiper passes behind.
const ORIGIN := Vector2(1.06, 3.09)
var _chips: Array[MeshInstance3D] = []
var _velocity: Array[Vector3] = []

func _pane(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, -3.25 - (p.y - 1.52) * (0.3 / 2.28) + 0.038)

func _ready() -> void:
	hide()
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color("acc9d6")
	var cracks := SurfaceTool.new()
	cracks.begin(Mesh.PRIMITIVE_TRIANGLES)
	cracks.set_material(glass)
	for spoke in 13:
		var p := ORIGIN
		var direction := Vector2.from_angle(TAU * (spoke + rng.randf()) / 13.0)
		for i in 7:
			var next := p + direction.rotated(rng.randf_range(-0.32, 0.32)) * rng.randf_range(0.035, 0.091)
			if not Rect2(0.55, 2.63, 0.79, 0.83).has_point(next):
				break
			_line(cracks, p, next, 0.0028 / (1.0 + i * 0.4))
			if i < 3:
				_line(cracks, p, p + direction.rotated(1.1) * 0.035, 0.001)
			p = next
	var web := MeshInstance3D.new()
	web.mesh = cracks.commit()
	add_child(web)
	var splinter := SurfaceTool.new()
	splinter.begin(Mesh.PRIMITIVE_TRIANGLES)
	splinter.set_material(glass)
	splinter.add_vertex(Vector3(-0.009, 0, 0))
	splinter.add_vertex(Vector3(0.007, -0.01, 0))
	splinter.add_vertex(Vector3(0.003, 0.028, 0))
	var chip := splinter.commit()
	for i in 19:
		var piece := MeshInstance3D.new()
		piece.mesh = chip
		piece.scale *= rng.randf_range(0.25, 1.15)
		add_child(piece)
		_chips.append(piece)
		_velocity.append(Vector3(rng.randf_range(-2.3, 0.5), rng.randf_range(0.45, 2.1), rng.randf_range(1.6, 2.45)))

func _line(mesh: SurfaceTool, a: Vector2, b: Vector2, width: float) -> void:
	var d := (b - a).orthogonal().normalized() * width
	for point: Vector2 in [a - d, a + d, b - d, b - d, a + d, b + d]:
		mesh.add_vertex(_pane(point))

func at(t: float) -> void:
	visible = t >= 0.0
	if visible:
		for i in _chips.size():
			var chip := _chips[i]
			chip.position = _pane(ORIGIN) + _velocity[i] * t + Vector3.DOWN * 4.905 * t * t
			chip.rotation = Vector3(i * 2.1, t * (12 + i), i + t * 7.0)
			chip.visible = chip.position.y > 2.62
