extends "res://levels/coop_test/room.gd"
# Canon: walk with the opening, not after it, and come in while the first voice is still going.

var run: ValveRun
var near: Ear
var far: Ear

func _build() -> void:
	CoopKit.end_wall(self, Vector3(-3, 0, 0), Vector3(3, 3.4, 0), 0.4, -2.2, 2.2, 0, 3.0)
	slab(Vector3(-17, -0.4, 0), Vector3(3.4, 0, -5), "5a3f48")
	slab(Vector3(-17, 3.4, 0.4), Vector3(3.4, 3.8, -13), "3b2a30")
	slab(Vector3(3, 0, 0.4), Vector3(3.4, 3.4, -5))
	slab(Vector3(-17, 0, 0), Vector3(-3, 3.4, 0.4))
	slab(Vector3(-17.4, 0, 0), Vector3(-17, 3.4, -13))
	# The near ear is round a corner, further from the first valve than the note lasts.
	slab(Vector3(-13.4, 0, -5), Vector3(-1.3, 3.4, -5.4))
	slab(Vector3(-13.4, 0, -5.4), Vector3(-13, 3.4, -13))
	slab(Vector3(-17, -0.4, -5), Vector3(-13, 0, -13), "5a3f48")
	slab(Vector3(-17, 0, -13), Vector3(-13, 3.4, -13.4))
	slab(Vector3(1.3, 0, -5), Vector3(3.4, 3.4, -5.4))
	near = ear("NearEar", "low", Vector3(-15, 1.4, -12.6), 0)
	run = ValveRun.new()
	run.name = "Run"
	run.position = Vector3(0, 0, -5.4)
	add_child(run)
	var end := -5.4 - run.gap * run.valves
	CoopKit.hall(self, Vector3(-1.3, 0, -5.4), Vector3(1.3, 3.0, end), "5b2f3a")
	for i in run.valves:
		CoopKit.lamp(self, Vector3(0, 2.6, -5.4 - run.gap * i), "ffc8b8", 5.0, 0.8)
	# Beyond.
	CoopKit.hall(self, Vector3(-5, 0, end), Vector3(9, 3.8, end - 8))
	CoopKit.end_wall(self, Vector3(-5, 0, 0), Vector3(9, 3.8, 0), end + 0.4, -1.3, 1.3, 0, 3.0)
	far = ear("FarEar", "high", Vector3(8.6, 1.4, end - 4), -90)
	run.listen(near, far)
	lamp(Vector3(-8, 3.0, -2.5), 10.0, 1.2)
	lamp(Vector3(-15, 3.0, -9), 8.0, 1.2)
	lamp(Vector3(5, 3.2, end - 4), 9.0, 1.2)
	finish(Vector3(-5, 0, 0), Vector3(9, 3.8, 0), end - 8, 0)
