extends RefCounted
# Both puppets use these loose pieces. Load them only for levels with a mascot.
var pieces := {}
var finish := ShaderMaterial.new()

func _init() -> void:
	finish.shader = load("res://levels/heights/shaders/haldie.gdshader")
	finish.set_shader_parameter(&"wear_map", load("res://world/textures/scan_wear/wear.webp"))
	var source: Node = load("res://models/creatures/haldie.glb").instantiate()
	for part: MeshInstance3D in source.get_children():
		pieces[String(part.name)] = part.mesh
	source.free()

func part(id: String, to: Node3D, at: Vector3, far := 0.0) -> Node3D:
	var joint := Node3D.new()
	joint.name = id
	joint.position = at
	to.add_child(joint)
	var m := MeshInstance3D.new()
	m.mesh = pieces[id]
	m.material_override = finish
	m.visibility_range_end = far
	var casting := ["h_body", "h_lid", "h_jaw", "h_drill"].find(id)
	if casting > 0:
		m.set_instance_shader_parameter(&"casting", float(casting))
	joint.add_child(m)
	return joint
