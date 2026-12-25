class_name LandingIsland extends Node3D
# Stand-in until open/sea is merged.

const ISLAND: PackedScene = preload("res://models/setpieces/island.glb")

func build(scene: Staging, _beats: Dictionary) -> void:
	var island: Node3D = ISLAND.instantiate()
	add_child(island)
	island.rotation_degrees.y = -90.0
	for spec: Array in [["lamp_jetty", 9.0, 26.0], ["lamp_yard_1", 12.0, 34.0], ["lamp_yard_2", 12.0, 34.0]]:
		var place := island.find_child(spec[0], true, false) as Node3D
		scene.lamp(Vector3.ZERO, Color("ffcf8a"), spec[1], spec[2], place)

func at(_t: float, _eye: Vector3) -> void:
	pass
