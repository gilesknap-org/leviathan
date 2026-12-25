extends "res://levels/coop_test/room.gd"
# The Line, taught: a counter to take it from, and one switch straight down below the edge. One stands, one hangs. Then a
# bridge comes out and there is nothing below but a puddle.

const LIP := -5.5
## Further than anyone can jump.
const GAP := 9.4
const DEEP := -7.0

var counter: Latch
var below: Latch
var bridge: Mover

func _build() -> void:
	var far := LIP - GAP
	var end := far - 5.0
	CoopKit.end_wall(self, Vector3(-4, 0, 0), Vector3(4, 4.6, 0), 0.4, -2.2, 2.2, 0, 3.0)
	slab(Vector3(-4, -0.4, 0.4), Vector3(4, 0, LIP), "474c50")
	slab(Vector3(-4, DEEP, LIP + 0.4), Vector3(4, -0.4, LIP))
	slab(Vector3(-4, DEEP - 0.4, LIP), Vector3(4, DEEP, far), "2d4a4c")
	slab(Vector3(-4, DEEP, far), Vector3(4, -0.4, far - 0.4))
	slab(Vector3(-4, -0.4, far), Vector3(4, 0, end), "474c50")
	slab(Vector3(-4.4, DEEP, 0.4), Vector3(-4, 4.6, end))
	slab(Vector3(-4.4, 4.6, 0.4), Vector3(4.4, 5.0, end), "3b4044")
	# The bridge waits in a slot in the right-hand wall.
	slab(Vector3(4, DEEP, 0.4), Vector3(4.4, 4.6, LIP))
	slab(Vector3(4, DEEP, LIP), Vector3(4.4, -0.6, far))
	slab(Vector3(4, 0, LIP), Vector3(4.4, 4.6, far))
	slab(Vector3(4, DEEP, far), Vector3(4.4, 4.6, end))
	slab(Vector3(4.4, -1.0, LIP), Vector3(8, -0.6, far))
	slab(Vector3(4.4, 0, LIP), Vector3(8, 0.4, far))
	slab(Vector3(7.6, -0.6, LIP), Vector3(8, 0, far))
	# It stops short of this side, so that whoever hangs there can still be hauled up past it.
	var long := GAP - 1.2
	bridge = mover("Bridge", Vector3(5.8, -0.2, far + long * 0.5), Vector3(3.2, 0.3, long), Vector3(-5.8, 0, 0), 1.8)
	counter = latch("Counter", Vector3(-3.9, 1.2, -2.6), 90.0)
	counter.verb = "Take the Line"
	below = latch("Below", Vector3(0.7, -3.9, LIP - 0.07), 180.0)
	below.extra_reach = 0.6
	below.thrown.connect(func() -> void: bridge.open())
	lamp(Vector3(0.7, -2.6, LIP - 1.4), 5.0, 1.4)
	lamp(Vector3(0, 4.0, -2.5), 9.0, 1.6)
	lamp(Vector3(0, 4.0, LIP - 5.0), 10.0, 1.4)
	lamp(Vector3(0, 4.0, far - 2.5), 8.0, 1.4)
	catcher(Vector3(0, DEEP + 1.1, LIP - GAP * 0.5), Vector3(8, 1.1, GAP), [Vector3(0, 0, -3.2), Vector3(0, 0, far - 2.0)])
	CoopKit.end_wall(self, Vector3(-4, 0, 0), Vector3(4, 4.6, 0), end, -2.2, 2.2, 0, 3.0)
	exit = Vector3(0, 0, end - 0.4)
