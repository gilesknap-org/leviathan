class_name UpgradeBench extends Interactable
# Opens the upgrade screen, where amber buys improvements.

func _ready() -> void:
	super()
	if verb == "Use":
		verb = "Use workbench"
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		_build()

func _build() -> void:
	var real := PickupModels.find(["upgrade_bench", "bench", "workbench"])
	if real:
		add_child(real)
	else:
		var bench := MeshInstance3D.new()
		bench.mesh = load("res://world/kit/workbench.res")
		bench.rotation.y = PI          # the kit's bench faces -Z, an Interactable faces +Z
		add_child(bench)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 0.95, 0.95)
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
