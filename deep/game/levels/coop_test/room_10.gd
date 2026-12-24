extends "res://levels/coop_test/room.gd"
# In Step: each of you is the other's gauge.

var lines: StepLines
var ways: Array[Mover] = []

func _build() -> void:
	CoopKit.hall(self, Vector3(-13, 0, 0), Vector3(13, 4, -20))
	CoopKit.end_wall(self, Vector3(-13, 0, 0), Vector3(13, 4, 0), 0.4, -2.2, 2.2, 0, 3.0)
	slab(Vector3(-7, 0, -4), Vector3(7, 4, -15), "3d4448")
	lines = StepLines.new()
	lines.name = "Lines"
	lines.position = Vector3(0, 0, -13.6)
	lines.wheel_a = Transform3D(Basis.IDENTITY, Vector3(-10, 1.3, 0))
	lines.wheel_b = Transform3D(Basis.IDENTITY, Vector3(10, 1.3, 0))
	add_child(lines)
	for x: float in [-1.0, 1.0]:
		slab(Vector3(x * 7, 0, -14.6), Vector3(x * 8.9, 4, -15))
		slab(Vector3(x * 11.1, 0, -14.6), Vector3(x * 13, 4, -15))
		slab(Vector3(x * 8.9, 2.7, -14.6), Vector3(x * 11.1, 4, -15))
		ways.append(mover("Way" + ("A" if x < 0 else "B"), Vector3(x * 10, 1.35, -14.8), Vector3(2.2, 2.7, 0.2), Vector3(0, 2.6, 0)))
		lamp(Vector3(x * 10, 3.4, -3), 9.0, 1.4)
		lamp(Vector3(x * 10, 3.4, -11), 9.0, 1.4)
	lamp(Vector3(0, 3.4, -17.5), 9.0, 1.4)
	lines.shut.connect(func() -> void:
		for way in ways:
			way.open())
	finish(Vector3(-13, 0, 0), Vector3(13, 4, 0), -20, 0)
