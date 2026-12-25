class_name LandingSea extends Node3D
# Stand-in until open/sea is merged.

var _sheets: Array[MeshInstance3D] = []

func build(_scene: Staging, _beats: Dictionary) -> void:
	var water: ShaderMaterial = WorldMaterials.make("sea")
	water.set_shader_parameter(&"swell", 0.55)
	for spread: Vector3 in [Vector3(260, 170, 0.0), Vector3(2600, 120, -0.9)]:
		var plane := PlaneMesh.new()
		plane.size = Vector2(spread.x, spread.x)
		plane.subdivide_width = int(spread.y)
		plane.subdivide_depth = int(spread.y)
		var sheet := MeshInstance3D.new()
		sheet.mesh = plane
		sheet.material_override = water
		sheet.position.y = spread.z
		add_child(sheet)
		_sheets.append(sheet)

func at(_t: float, boat: Transform3D) -> void:
	_sheets[0].position = Vector3(boat.origin.x, 0, boat.origin.z)

func height(_x: float, z: float, t: float) -> float:
	return sin(z * 0.07 + t * 0.75) * 1.2

func ride(x: float, z: float, yaw: float, t: float) -> Transform3D:
	var turn := Basis.from_euler(Vector3(cos(z * 0.07 + t * 0.75) * 0.085, yaw + sin(t * 0.31) * 0.02, sin(t * 0.67) * 0.07 + sin(t * 1.31 + 2.0) * 0.03))
	return Transform3D(turn, Vector3(x, height(x, z, t), z))
