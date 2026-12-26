class_name HoistModel
# A steel cupboard in the wall with a lifting shutter: big enough for a tea urn, or for one engineer
# with their knees up.

static func build(top: Node3D) -> void:
	var steel := Build.paint("7f8683", 0.7, 0.5)
	var dark := Build.paint("24282a", 0.5, 0.7)
	var yellow := Build.paint("c98f1e", 0.2, 0.6)
	var at := Build.joint(top, "Model", Vector3(0, 0, 1.0))
	Build.part(at, Build.block(Vector3(1.494, 0.12, 0.894), 0.02), steel, Vector3(0, 0.5, 0))
	Build.part(at, Build.block(Vector3(1.488, 0.5, 0.86), 0.02), Build.paint("4a6e6e", 0.3, 0.6), Vector3(0, 0.25, 0))
	for s: float in [-1.0, 1.0]:
		Build.part(at, Build.block(Vector3(0.12, 2.2, 0.9), 0.02), steel, Vector3(s * 0.69, 1.1, 0))
		Build.part(at, Build.tube(0.012, 0.012, 1.4, 8), dark, Vector3(s * 0.57, 1.25, -0.3))
	Build.part(at, Build.block(Vector3(1.494, 0.3, 0.894), 0.02), steel, Vector3(0, 2.1, 0))
	Build.part(at, Build.block(Vector3(1.26, 1.5, 0.05), 0.01), dark, Vector3(0, 1.3, 0.4))
	Build.part(at, Build.block(Vector3(1.24, 0.3, 0.05), 0.01), yellow, Vector3(0, 1.8, -0.38))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.75, 0)
	lamp.light_color = Color("ffc27a")
	lamp.light_energy = 1.2
	lamp.omni_range = 2.6
	at.add_child(lamp)
	Build.part(at, Build.ball(Vector3(0.12, 0.06, 0.12)), Build.paint("ffd9a0", 0.0, 0.4, 3.0), Vector3(0, 1.93, 0))
	var sign := Label3D.new()
	sign.text = "FOOD ONLY"
	sign.font = Look.font(&"Heavy")
	sign.font_size = 96
	sign.pixel_size = 0.0014
	sign.modulate = Color("1c1a16")
	sign.outline_size = 0
	sign.position = Vector3(0, 1.8, -0.407)
	sign.rotation_degrees.y = 180
	at.add_child(sign)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2.25, 0.9)
	shape.shape = box
	shape.position.y = 1.12
	body.add_child(shape)
	at.add_child(body)
