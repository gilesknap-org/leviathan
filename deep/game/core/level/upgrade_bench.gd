class_name UpgradeBench extends Interactable
# Opens the upgrade screen, where amber buys improvements.

func _ready() -> void:
	super()
	if verb == "Use":
		verb = "Work at the bench"
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		_build()

func _build() -> void:
	var real := PickupModels.find(["upgrade_bench", "bench", "workbench"])
	if real:
		add_child(real)
	else:
		var steel := Build.paint("4a5055", 0.75, 0.5)
		Build.part(self, Build.block(Vector3(1.6, 0.08, 0.7), 0.02), Build.paint("5b3a20", 0.0, 0.7), Vector3(0, 0.9, 0))
		for x: float in [-0.7, 0.7]:
			for z: float in [-0.27, 0.27]:
				Build.part(self, Build.block(Vector3(0.07, 0.88, 0.07), 0.01), steel, Vector3(x, 0.44, z))
		Build.part(self, Build.block(Vector3(1.6, 0.7, 0.05), 0.01), steel, Vector3(0, 1.4, -0.33))
		for i in 5:
			Build.part(self, Build.block(Vector3(0.03, 0.18 + i * 0.03, 0.02), 0.005), Build.paint("8f9599", 1.0, 0.3), Vector3(-0.5 + i * 0.18, 1.42, -0.29))
		Build.part(self, Build.block(Vector3(0.22, 0.14, 0.16), 0.02), Build.paint("a03224", 0.3, 0.5), Vector3(0.5, 1.0, 0.05))
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 0.95, 0.7)
		shape.shape = box
		shape.position.y = 0.47
		body.add_child(shape)
		add_child(body)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0, 2.1, 0.2)
	lamp.rotation_degrees.x = -80
	lamp.light_color = Color("ffcf8f")
	lamp.light_energy = 4.0
	lamp.spot_range = 3.5
	lamp.spot_angle = 48
	add_child(lamp)

func use_point() -> Vector3:
	return global_transform * Vector3(0, 1.0, 0.1)

func _use(player: Player) -> void:
	var level := Game.level as Level
	if level and level.hud:
		level.hud.open_bench(player)
