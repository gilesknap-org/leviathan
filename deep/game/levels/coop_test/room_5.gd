extends "res://levels/coop_test/room.gd"
# Dead Weight: you weigh what hangs from you, and the other side can be made to weigh more.

const DECK := 5.4
var lift: CounterLift
var chute: Interactable
var chain: Interactable

func _build() -> void:
	CoopKit.hall(self, Vector3(-12, 0, 0), Vector3(7, 11, -17))
	CoopKit.end_wall(self, Vector3(-12, 0, 0), Vector3(7, 11, 0), 0.4, -2.2, 2.2, 0, 3.4)
	slab(Vector3(-12, 0, -7.45), Vector3(7, DECK, -17), "4a5055")
	lift = CounterLift.new()
	lift.name = "Lift"
	lift.position = Vector3(3, 0, -6)
	lift.other = Vector3(-6, 0, 0)
	lift.rise = DECK
	add_child(lift)
	# The wheels the chain runs over, hung from the roof.
	for x: float in [-3.0, 3.0]:
		Build.part(self, Build.tube(0.17, 0.17, 0.1), Build.paint("3d4448", 0.7, 0.5), Vector3(x, 9.9, -6), Vector3(90, 0, 0))
		CoopKit.slab(self, Vector3(x - 0.05, 9.85, -6.05), Vector3(x + 0.05, 11, -5.95), "4a5055", false)
	Build.part(self, Build.block(Vector3(6.0, 0.18, 0.12)), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 10.2, -6))
	chute = _lever("Chute", "to open the chute", Vector3(-5.2, 1.2, -5.0))
	chute.used.connect(func(p: Player) -> void: lift.ask(&"dump", Pair.slot_of(p)))
	chain = _lever("Chain", "to pull the hopper chain", Vector3(-11.6, 1.3, -4.0))
	chain.used.connect(func(p: Player) -> void: lift.ask(&"fill", Pair.slot_of(p)))
	for x: float in [-9.0, -2.0, 4.0]:
		lamp(Vector3(x, 9, -4), 13.0, 1.8)
	catcher(Vector3(0, -6, 0), Vector3(1, 1, 1), [Vector3(0, 0, -2)])
	finish(Vector3(-12, DECK, 0), Vector3(7, 11, 0), -17, DECK)

func _lever(id: String, verb: String, at: Vector3) -> Interactable:
	var i := Interactable.new()
	i.name = id
	i.verb = verb
	i.hold_time = 0.3
	i.position = at
	Build.part(i, Build.block(Vector3(0.2, at.y, 0.2)), Build.paint("4a5055", 0.7, 0.5), Vector3(0, -at.y * 0.5, 0))
	Build.part(i, Build.tube(0.025, 0.025, 0.5), Build.paint("e39a3b", 0.4, 0.5), Vector3(0, 0.15, 0), Vector3(30, 0, 0))
	add_child(i)
	return i
