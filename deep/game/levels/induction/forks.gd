extends "res://levels/coop_test/room.gd"
# The forks, taught: a counter to take them from, and a gate with a frill of each kind beside it that opens when both are
# ringing. Nothing to fall into, nothing to hurry for.

var counter: Latch
var high: Ear
var low: Ear
var gate: Mover

func _build() -> void:
	CoopKit.hall(self, Vector3(-3.6, 0, 0), Vector3(3.6, 3.6, -10))
	CoopKit.end_wall(self, Vector3(-3.6, 0, 0), Vector3(3.6, 3.6, 0), 0.4, -2.2, 2.2, 0, 3.0)
	CoopKit.end_wall(self, Vector3(-3.6, 0, 0), Vector3(3.6, 3.6, 0), -10, -1.5, 1.5, 0, 2.8)
	gate = mover("Gate", Vector3(0, 1.4, -10.2), Vector3(3.0, 2.8, 0.2), Vector3(0, 2.7, 0))
	counter = latch("Counter", Vector3(-3.5, 1.2, -3.0), 90.0)
	counter.verb = "Take the forks"
	high = ear("High", "high", Vector3(-2.6, 1.4, -9.9))
	low = ear("Low", "low", Vector3(2.6, 1.4, -9.9))
	lamp(Vector3(0, 3.1, -3), 9.0, 1.6)
	lamp(Vector3(0, 3.1, -8), 8.0, 1.4)
	exit = Vector3(0, 0, -10.4)

func _physics_process(_delta: float) -> void:
	if Coop.host and high.note("high") > 0.0 and low.note("low") > 0.0:
		gate.open()
