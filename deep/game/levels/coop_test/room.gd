extends Node3D
# One puzzle of the test level. Runs along -Z from this node, where the last room's door let people out, to `exit`.

var exit := Vector3.ZERO
var door: TwoHander
var catchers: Array[FallCatcher] = []

func _enter_tree() -> void:
	if get_child_count():
		return
	var point := Checkpoint.new()
	point.name = "Checkpoint"
	point.size = Vector3(5, 3, 2)
	point.position = Vector3(0, 1.2, -1.0)
	var mark := Marker3D.new()
	mark.position = Vector3(0, -1.15, 0)
	point.add_child(mark)
	add_child(point)
	_build()

func _build() -> void:
	pass

func slab(a: Vector3, b: Vector3, colour := "565c60") -> StaticBody3D:
	return CoopKit.slab(self, a, b, colour)

func ring(id: String, kind: String, at: Vector3, turn := 0.0) -> LineRing:
	return CoopKit.ring(self, id, kind, at, turn)

func lamp(at: Vector3, reach := 13.0, energy := 2.2) -> void:
	CoopKit.lamp(self, at, "cfe0e6", reach, energy)

func words(text: String, at: Vector3, turn := 0.0, size := 0.22) -> void:
	CoopKit.words(self, text, at, turn, size)

func ear(id: String, wants: String, at: Vector3, turn := 0.0) -> Ear:
	var e := Ear.new()
	e.name = id
	e.wants = wants
	e.position = at
	e.rotation_degrees.y = turn
	add_child(e)
	return e

func mover(id: String, at: Vector3, size: Vector3, travel: Vector3, seconds := 1.2) -> Mover:
	var m := Mover.new()
	m.name = id
	m.position = at
	m.size = size
	m.travel = travel
	m.seconds = seconds
	add_child(m)
	return m

func latch(id: String, at: Vector3, turn: float) -> Latch:
	var l := Latch.new()
	l.name = id
	l.position = at
	l.rotation_degrees.y = turn
	add_child(l)
	return l

func catcher(at: Vector3, size: Vector3, spots: Array[Vector3]) -> FallCatcher:
	var c := FallCatcher.new()
	c.name = "Catch%d" % catchers.size()
	c.position = at
	c.size = size
	add_child(c)
	catchers.append(c)
	_give_spots.call_deferred(c, spots)
	return c

func _give_spots(c: FallCatcher, spots: Array[Vector3]) -> void:
	for spot in spots:
		c.spots.append(to_global(spot))

## A straight ramp, `wide` across.
func ramp(from: Vector3, to: Vector3, wide: float) -> void:
	var length := from.distance_to(to)
	var body := CoopKit.slab(self, Vector3(-wide * 0.5, -0.3, -length * 0.5), Vector3(wide * 0.5, 0, length * 0.5), "474c50")
	body.transform = Transform3D(Basis.looking_at(to - from), (from + to) * 0.5) * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0))

## The heavy door at the end, in a wall across at z, and the lobby beyond it. Sets `exit`.
func finish(a: Vector3, b: Vector3, z: float, y: float) -> void:
	CoopKit.end_wall(self, a, b, z, -2.2, 2.2, y, 3.0)
	door = TwoHander.new()
	door.name = "Door"
	door.position = Vector3(0, y, z - 0.2)
	add_child(door)
	CoopKit.hall(self, Vector3(-3, y, z - 0.4), Vector3(3, y + 3.4, z - 3.4))
	lamp(Vector3(0, y + 2.8, z - 1.8), 7.0, 1.4)
	lamp(Vector3(0, y + 3.6, z + 2.0), 9.0, 1.4)
	exit = Vector3(0, y, z - 3.4)
