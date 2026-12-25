extends "res://levels/coop_test/room.gd"
# The Lock-keepers: a ladder climbed by two people a rung at a time. Nobody can raise themselves.

const B1 := 4.6
const A1 := 6.0
const OUT := 9.4
var locks: Sluice
var paddles := {}

func _build() -> void:
	slab(Vector3(-6, -0.4, 0), Vector3(6, 0, -5.9), "474c50")
	for x: float in [-6.4, 6.0]:
		slab(Vector3(x, -10, 0), Vector3(x + 0.4, 14, -19))
	slab(Vector3(-6.4, 14, 0), Vector3(6.4, 14.4, -19), "3b4044")
	slab(Vector3(-6, -10.4, -5.5), Vector3(6, -10, -10.5))
	slab(Vector3(-6, -10, -5.5), Vector3(6, -0.4, -5.9))
	CoopKit.end_wall(self, Vector3(-6, 0, 0), Vector3(6, 14, 0), 0.4, -2.2, 2.2, 0, 3.4)
	# Between the locks, a wall with a barred window right up it.
	for x: float in [-6.0, -1.4, 0.8, 5.6]:
		slab(Vector3(x, -10, -5.9), Vector3(x + (0.4 if absf(x) > 2 else 0.6), 13, -10.1))
	slab(Vector3(-0.8, -10, -5.9), Vector3(0.8, 13, -6.3))
	# A plate above head height, or somebody alone could wait for the other raft to sink to where they can climb it.
	for x: float in [-3.5, 3.5]:
		slab(Vector3(x - 2.1, 2.1, -5.9), Vector3(x + 2.1, 4.8, -5.7))
	locks = Sluice.new()
	locks.name = "Locks"
	locks.lock_a = Vector3(-3.5, -0.6, -8)
	locks.lock_b = Vector3(3.5, -0.6, -8)
	locks.bore = Vector2(4.1, 4.2)
	add_child(locks)
	# Behind each lock: rock, with a ledge let into it, and the way out over the top.
	slab(Vector3(-6, -10, -10.1), Vector3(0, A1, -13), "4a5055")
	slab(Vector3(0, -10, -10.1), Vector3(6, B1, -13), "4a5055")
	slab(Vector3(0, B1, -10.1), Vector3(0.6, OUT, -13), "4a5055")
	slab(Vector3(-6, A1, -12.6), Vector3(6, OUT, -13))
	slab(Vector3(0.6, B1, -12.6), Vector3(6, A1, -13))
	slab(Vector3(-6, OUT - 0.4, -10.1), Vector3(6, OUT, -18), "474c50")
	paddles.a0 = locks.add_paddle(0, "A0", Vector3(-5.3, 1.1, -5.6), 90)
	paddles.b1 = locks.add_paddle(1, "B1", Vector3(5.5, B1 + 1.1, -10.6), -90)
	paddles.a1 = locks.add_paddle(0, "A1", Vector3(-5.5, A1 + 1.1, -10.6), 90)
	paddles.b2 = locks.add_paddle(1, "B2", Vector3(5.5, OUT + 1.1, -10.6), -90)
	for y: float in [3.0, 8.0, 12.5]:
		lamp(Vector3(-3.5, y, -7), 9.0, 1.4)
		lamp(Vector3(3.5, y, -7), 9.0, 1.4)
	finish(Vector3(-6, OUT, 0), Vector3(6, 14, 0), -18, OUT)
