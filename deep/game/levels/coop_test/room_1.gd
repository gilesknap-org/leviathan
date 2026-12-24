extends "res://levels/coop_test/room.gd"
# The Window Cleaner: one is the winch, the other the jib. Three latches round a shaft open a hatch under the gantry.

var latches: Array[Latch] = []
var hatch: Mover

func _build() -> void:
	# The gantry, the shaft in front of it, and the far gantry.
	slab(Vector3(-7, -0.4, 0), Vector3(7, 0, -4), "474c50")
	slab(Vector3(-7.4, -12, -0.5), Vector3(-7, 6, -13))
	slab(Vector3(-7.4, -12, -13), Vector3(-7, 1.5, -18.4))
	slab(Vector3(-7.4, 4.5, -13), Vector3(-7, 6, -18.4))
	slab(Vector3(7, -12, 0), Vector3(7.4, 6, -18.4))
	slab(Vector3(-7.4, 6, 0), Vector3(7.4, 6.4, -18.4), "3b4044")
	slab(Vector3(-7, -12, -0.5), Vector3(7, -11.6, -13), "2d4a4c")
	slab(Vector3(-7, -11.6, -13), Vector3(7, 1.5, -18), "474c50")
	CoopKit.end_wall(self, Vector3(-7, 0, 0), Vector3(7, 6, 0), 0.4, -2.2, 2.2, 0, 3.4)
	# Under the gantry: a wall with a hatch in it, four metres down.
	CoopKit.end_wall(self, Vector3(-7, -11.6, 0), Vector3(7, -0.4, 0), -0.1, -1.6, 1.6, -4, 2.8)
	hatch = mover("Hatch", Vector3(0, -2.6, -0.02), Vector3(3.2, 2.8, 0.15), Vector3(3.3, 0, 0))
	# Behind it, a passage out to the side and up to the far gantry.
	slab(Vector3(-11.4, -4.4, -0.1), Vector3(2, -4, 3.5), "474c50")
	slab(Vector3(2, -4, -0.1), Vector3(2.4, -0.8, 3.5))
	slab(Vector3(-11.4, -4, 3.5), Vector3(2.4, -0.8, 3.9))
	slab(Vector3(-11.4, -0.8, -0.1), Vector3(2.4, -0.4, 3.9), "3b4044")
	slab(Vector3(-11.4, -4.4, 3.9), Vector3(-11, 6, -18.4))
	ramp(Vector3(-9.2, -4, -0.1), Vector3(-9.2, 1.5, -13.4), 3.6)
	slab(Vector3(-11, 1.1, -13.3), Vector3(-7, 1.5, -18), "474c50")
	slab(Vector3(-11, 1.5, -18), Vector3(-7, 6, -18.4))
	for at: Array in [["Latch1", Vector3(-4.2, -3.2, -4.6), 90.0], ["Latch2", Vector3(4.7, -5.6, -4.6), -90.0]]:
		var side := signf(at[1].x)
		slab(at[1] + Vector3(side * 0.1, -1.2, -0.7), Vector3(side * 7.0, at[1].y + 1.4, at[1].z + 0.7), "6a5a3c")
		latches.append(latch(at[0], at[1], at[2]))
		lamp(at[1] + Vector3(-side * 0.8, 1.4, -0.6), 4.0, 1.2)
	# The third is under the overhang: the line bends round the lip, and hauling pulls you in to it.
	latches.append(latch("Latch3", Vector3(0, -7.4, -0.56), 180.0))
	lamp(Vector3(0, -6.0, -1.4), 5.0, 1.2)
	for l in latches:
		l.hold_time = 0.45
		l.extra_reach = 0.3
		l.thrown.connect(_on_latch)
	lamp(Vector3(0, 4.5, -4), 14.0)
	lamp(Vector3(-9, 0.5, -8), 9.0, 1.2)
	lamp(Vector3(-6, -1.6, 2), 9.0, 1.2)
	words("NO STEP", Vector3(0, -0.2, -4.02), 180.0, 0.18)
	catcher(Vector3(0, -10.4, -6.5), Vector3(14, 1.2, 13), [Vector3(-2, 0, -2), Vector3(0, -4, 1.8), Vector3(0, 1.5, -15)])
	finish(Vector3(-7, 1.5, 0), Vector3(7, 6, 0), -18, 1.5)

func _on_latch() -> void:
	if latches.all(func(l: Latch) -> bool: return l.on):
		hatch.open()
