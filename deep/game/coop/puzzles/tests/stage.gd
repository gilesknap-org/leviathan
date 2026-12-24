class_name CoopStage extends Level
# An empty grey stage with two scripted players, for trying one thing at a time.

var a: ScriptedPlayer
var b: ScriptedPlayer
var pa := Pilot.new()
var pb := Pilot.new()
var line: CoopLine
var starts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(1.5, 0, 0)]

func _init() -> void:
	level_id = &"coop_stage"
	name = "Stage"

func _spawn_player() -> void:
	a = _one("Marlow", 0)
	b = _one("Moss", 1)
	player = a
	pa.setup(a)
	pb.setup(b)
	add_child(pa)
	add_child(pb)
	line = CoopTools.equip(self, true)

func _one(who: String, slot: int) -> ScriptedPlayer:
	var p := ScriptedPlayer.new()
	p.name = who
	p.set_meta(&"coop_slot", slot)
	p.position = starts[slot]
	add_child(p)
	return p

func slab(from: Vector3, to: Vector3, colour := "565c60") -> StaticBody3D:
	return CoopKit.slab(self, from, to, colour)

func ring(kind: String, at: Vector3, id: String, turn := 0.0) -> LineRing:
	return CoopKit.ring(self, id, kind, at, turn)

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func secs(t: float) -> void:
	await ticks(roundi(t * Engine.physics_ticks_per_second))

## Wait until `when` is true. False if it never was.
func until(when: Callable, most := 10.0) -> bool:
	for i in roundi(most * Engine.physics_ticks_per_second):
		if when.call():
			return true
		await get_tree().physics_frame
	return false
