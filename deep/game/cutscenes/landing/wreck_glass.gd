extends Node3D
# The starboard windscreen is raked 30 cm from floor to roof. The cracks lie just
# inside the pane so they share its perspective and the outside wiper passes behind.
const ORIGIN := Vector2(1.06, 3.09)
const PANE := Rect2(0.55, 2.63, 0.79, 0.83)
var _web: Array[MeshInstance3D] = []
var _chips: Array[MeshInstance3D] = []
var _velocity: Array[Vector3] = []

func _pane(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, -3.25 - (p.y - 1.52) * (0.3 / 2.28) + 0.034)

func _ready() -> void:
	hide()
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.vertex_color_use_as_albedo = true
	glass.albedo_color = Color("acc9d6")
	var stages: Array[SurfaceTool] = []
	for i in 3:
		var cracks := SurfaceTool.new()
		cracks.begin(Mesh.PRIMITIVE_TRIANGLES)
		cracks.set_material(glass)
		stages.append(cracks)
	for spoke in 11:
		var direction := Vector2.from_angle(TAU * (spoke + rng.randf()) / 11.0)
		_branch(stages, rng, ORIGIN, direction, rng.randi_range(5, 16), true)
	for stage in stages:
		var web := MeshInstance3D.new()
		web.mesh = stage.commit()
		add_child(web)
		_web.append(web)
	var splinter := SurfaceTool.new()
	splinter.begin(Mesh.PRIMITIVE_TRIANGLES)
	splinter.set_material(glass)
	splinter.set_color(Color(1, 1, 1, 0.72))
	splinter.add_vertex(Vector3(-0.009, 0, 0))
	splinter.add_vertex(Vector3(0.007, -0.01, 0))
	splinter.add_vertex(Vector3(0.003, 0.028, 0))
	var chip := splinter.commit()
	for i in 9:
		var piece := MeshInstance3D.new()
		piece.mesh = chip
		piece.scale *= rng.randf_range(0.4, 0.9)
		add_child(piece)
		_chips.append(piece)
		_velocity.append(Vector3(rng.randf_range(-1.9, 0.65), rng.randf_range(-2.85, -1.55), rng.randf_range(1.6, 2.4)))

func _branch(stages: Array[SurfaceTool], rng: RandomNumberGenerator, p: Vector2, direction: Vector2, count: int, main: bool) -> void:
	for i in count:
		var next := p + direction.rotated(rng.randf_range(-0.52, 0.52)) * rng.randf_range(0.012, 0.045)
		if not PANE.has_point(next):
			break
		var radius := p.distance_to(ORIGIN)
		var mesh := stages[mini(2, int(radius / 0.096))]
		var width := (0.0019 if main else 0.00086) * (1.0 - float(i) / count * 0.75)
		var d := (next - p).orthogonal().normalized() * width
		# Facets glint in short, broken lengths. Most of the split is translucent.
		var glint := pow(rng.randf(), 3.0)
		mesh.set_color(Color(1, 1, 1, 0.20 + 0.8 * glint))
		for point: Vector2 in [p - d, p + d, next - d, next - d, p + d, next + d]:
			mesh.add_vertex(_pane(point))
		if main and rng.randf() < 0.44:
			var angle := rng.randf_range(0.45, 1.32) * (-1 if rng.randf() < 0.5 else 1)
			_branch(stages, rng, next, direction.rotated(angle), rng.randi_range(2, 5), false)
		p = next

func at(t: float) -> void:
	visible = t >= 0.0
	if not visible:
		return
	for i in _web.size():
		_web[i].visible = t >= i * 0.025
	for i in _chips.size():
		var chip := _chips[i]
		chip.position = _pane(ORIGIN) + _velocity[i] * t + Vector3.DOWN * 4.905 * t * t
		chip.rotation = Vector3(i * 2.1, t * (12 + i), i + t * 7.0)
		chip.transparency = smoothstep(0.12, 0.19, t)
		chip.visible = t < 0.19 and chip.position.y > 2.62
