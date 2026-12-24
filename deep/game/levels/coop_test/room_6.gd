extends "res://levels/coop_test/room.gd"
# Push Me: a playground swing over nothing, and the one on the ledge is pushing.

const FAR := -22.0
## Too high for a swing nobody pushes: that one brings your hands to about 2.4 m here.
const TOP := 3.4
var wheel: LineRing

func _build() -> void:
	slab(Vector3(-6, -0.4, 0), Vector3(6, 0, -4), "474c50")
	for x: float in [-6.4, 6.0]:
		slab(Vector3(x, -14, 0), Vector3(x + 0.4, 10, -28))
	slab(Vector3(-6.4, 10, 0), Vector3(6.4, 10.4, -28), "3b4044")
	CoopKit.end_wall(self, Vector3(-6, 0, 0), Vector3(6, 10, 0), 0.4, -2.2, 2.2, 0, 3.4)
	slab(Vector3(-6, 7.6, -11.8), Vector3(6, 8.0, -12.2), "6a5a3c")
	wheel = ring("Wheel", "running", Vector3(0, 7.2, -12))
	slab(Vector3(-6, TOP - 0.4, FAR), Vector3(6, TOP, -27), "474c50")
	slab(Vector3(-6, -14, FAR), Vector3(6, TOP - 0.4, FAR - 0.4))
	lamp(Vector3(0, 9, -5), 16.0)
	lamp(Vector3(0, 9, -20), 16.0)
	lamp(Vector3(0, -12, -12), 14.0, 1.0)
	catcher(Vector3(0, -11, -14), Vector3(12.4, 2, 28), [Vector3(0, 0, -2), Vector3(0, TOP, FAR - 2.0)])
	finish(Vector3(-6, TOP, 0), Vector3(6, 10, 0), -27, TOP)
