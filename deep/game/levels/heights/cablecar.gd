class_name HeightsCableCar extends Node3D
# The cable car hangs here with its gate shut. One boards it at the Kettle.

func _ready() -> void:
	var car := HeightsParts.body(&"wood")
	car.name = "Car"
	add_child(car)
	car.add_child(HeightsParts.part(self, "cablecar"))
	HeightsParts.block(car, Vector3(3.4, 0.2, 4.0), Vector3(0, -0.1, 0))
	HeightsParts.block(car, Vector3(3.6, 0.2, 4.2), Vector3(0, 2.8, 0))
	HeightsParts.block(car, Vector3(3.4, 2.7, 0.12), Vector3(0, 1.35, -2.0))
	for x: float in [-1.7, 1.7]:
		HeightsParts.block(car, Vector3(0.12, 2.7, 4.0), Vector3(x, 1.35, 0))
		HeightsParts.block(car, Vector3(0.6, 2.7, 0.12), Vector3(x * 0.82, 1.35, 2.0))
	var gate := HeightsParts.part(self, "cargate")
	gate.position = Vector3(0, 0, 2.0)
	car.add_child(gate)
	HeightsParts.block(car, Vector3(2.2, 2.6, 0.12), Vector3(0, 1.3, 2.0))
