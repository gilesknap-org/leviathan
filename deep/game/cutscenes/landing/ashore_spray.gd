extends MultiMeshInstance3D
# A little water knocked off the wet boards at each palm strike. Each drop is drawn
# only between takeoff and landing, stretched along the tangent of its arc.
const COUNT := 18

func _ready() -> void:
	var drop := SphereMesh.new()
	drop.radial_segments = 6
	drop.rings = 3
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("7597ab")
	water.roughness = 0.12
	drop.material = water
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = drop
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func at(t: float) -> void:
	visible = t >= 1.3 and t < 2.24
	if not visible:
		return
	var drawn := 0
	for i in COUNT:
		var age := t - (1.32 if i < COUNT / 2 else 1.88) - 0.01 * (i % 5)
		var speed := 0.43 + 0.095 * (i % 7)
		var y := age * (speed - 4.905 * age)
		if y <= 0.0:
			continue
		var way := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var at_ := Vector3(0.17, -0.008, -0.40) if i < COUNT / 2 else Vector3(-0.17, -0.008, -0.47)
		at_ += way * (0.065 + age * 0.68) + Vector3.UP * y
		var velocity := way * 0.68 + Vector3.UP * (speed - 9.81 * age)
		var shape := Basis(Quaternion(Vector3.UP, velocity.normalized()))
		shape = shape.scaled_local(Vector3(0.004, 0.006 * velocity.length(), 0.004))
		multimesh.set_instance_transform(drawn, Transform3D(shape, at_))
		drawn += 1
	multimesh.visible_instance_count = drawn
