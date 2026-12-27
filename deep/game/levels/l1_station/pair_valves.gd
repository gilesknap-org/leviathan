class_name PairValves extends Node3D
# The Labelled Room in the valve room, for two (group coop_only): the breaker's main is flooded, and will not close until
# it is settled. A glass wall parts the room. North of it hang three cards that say which wheels to open; south of it are
# the wheels, with nothing on them but their spokes, and the crest that says which card is today's. Whoever has the
# crest must speak first. Then the main valve, north, whose needle is south. The course's room is
# levels/coop_test/room_2.gd. It cannot begin before the tunnel's fight is won, or with only one of them in here.

const SOLVED := &"l1_valves"
## The room: x, z and floor, and where the wall across it stands.
const LO := Vector3(-20, -4, -52)
const HI := Vector3(-8, 0, -44)
const WALL := -48.0
const KIT := "res://world/kit/%s.res"
## The doorway in it, and as much to either side as the door needs so as not to touch anybody.
const DOORWAY := Vector2(-11.3, -8.7)
## Half of what the wall is thick.
const HALF_WALL := 0.25
## What Tully says as the cards and the crest come to light.
const CARDS_LINE := &"d1_valves_two"
## From the middle of the wall to what hangs on it: the concrete swells to 0.32.
const OUT := 0.345
## The middle of the three cards, which just fit on the concrete: past it are the window's strip and whoever stands by the door.
const CARDS := -13.94
## The first of four that show how high the water stands: over the bench and clear of the pipes.
const GAUGES := Vector3(-12.8, -1.47, -51.52)

var valves: ValveSet
var door: Mover
var covers: Array[Mover] = []
var breaker: Breaker

var _fight: EncounterZone
func _ready() -> void:
	_wall()
	door = _mover("GlassDoor", Vector3(-10, -2.4, WALL + 0.34), Vector3(1.8, 3.2, 0.08), Vector3(-1.75, 0, 0), 0.9)
	_glaze(door)
	covers = [_mover("CardCover", Vector3(CARDS, -2.3, WALL - 0.44), Vector3(4.05, 1.56, 0.05), Vector3(0, 1.6, 0), 1.2),
		_mover("CrestCover", Vector3(-13.6, -2.3, WALL + 0.45), Vector3(0.8, 0.8, 0.04), Vector3(0, 1.4, 0), 1.2)]
	for c in covers:
		_board(c)
	# Each runs between two rails that stand on the wall. The big one's begin over the cards, which are read from the side too,
	# and shut it stands on two feet.
	for x: float in [-0.42, 0.42]:
		Build.part(self, Build.block(Vector3(0.05, 2.3, 0.2), 0.01), Build.paint("3a464f", 0.7, 0.5), Vector3(-13.6 + x, -1.6, WALL + 0.39))
	for x: float in [-2.045, 2.045]:
		for rail: Vector2 in [Vector2(-0.82, 1.5), Vector2(-3.11, 0.06)]:
			Build.part(self, Build.block(Vector3(0.05, rail.y, 0.2), 0.01), Build.paint("3a464f", 0.7, 0.5), Vector3(CARDS + x, rail.x, WALL - 0.39))
	for i in 4:
		Build.part(self, Build.tube(0.035, 0.035, 0.2), Build.paint("4a5055", 0.7, 0.5), GAUGES + Vector3(i * 0.6, 0, -0.12), Vector3(90, 0, 0))
	valves = ValveSet.new()
	valves.name = "Valves"
	# In its own space the wheels are towards +X, which is south here, and it runs along -Z, which is east.
	valves.position = Vector3(LO.x, LO.y, WALL)
	valves.rotation_degrees.y = -90.0
	valves.places = _places()
	add_child(valves)
	valves.solved.connect(_solved)
	_begin.call_deferred()

## From the level's space to the valves': a place, and which way it faces in degrees.
func _spot(at: Vector3, turn: float) -> Array:
	return [Vector3(at.z - WALL, at.y - LO.y, LO.x - at.x), turn + 90.0]

func _places() -> Dictionary:
	var out := {
		papers = _spot(Vector3(CARDS, -2.3, WALL - OUT), 180.0),
		crest = _spot(Vector3(-13.6, -2.3, WALL + OUT), 0.0),
		dial = _spot(Vector3(-15.1, -2.2, WALL + OUT), 0.0),
		main = _spot(Vector3(-19.4, -2.25, -50.0), 90.0),
		up = _spot(Vector3(-19.35, -2.8, -50.6), 90.0),
		down = _spot(Vector3(-19.35, -2.8, -49.4), 90.0),
		drain = _spot(Vector3(-9.0, -2.9, -51.35), 0.0),
		pool = [Vector3(0.25, 0, -0.25), Vector3(3.75, 0, -11.75)]}
	var wheels := [-18.6, -17.2, -15.8, -12.2, -10.4]
	for i in wheels.size():
		out["wheel%d" % i] = _spot(Vector3(wheels[i], -2.55, -44.42), 180.0)
	for i in 4:
		out["needle%d" % i] = _spot(GAUGES + Vector3(i * 0.6, 0, 0), 0.0)
	return out

func _mover(id: String, at: Vector3, size: Vector3, travel: Vector3, seconds: float) -> Mover:
	var m := Mover.new()
	m.name = id
	m.position = at
	m.size = size
	m.travel = travel
	m.seconds = seconds
	m.keeps = false
	m.colour = "4a5a66"
	add_child(m)
	return m

## What covers the cards and the crest is a board of painted sheet steel, stiffened, with a rolled edge and a yellow foot.
func _board(m: Mover) -> void:
	(m.body.find_children("*", "MeshInstance3D", true, false)[0] as Node3D).hide()
	var s := m.size
	var sheet := Build.paint("8a968c", 0.1, 0.75)
	var edge := Build.paint("66726a", 0.2, 0.7)
	Build.part(m.body, Build.block(Vector3(s.x - 0.01, s.y - 0.01, 0.02), 0.004), sheet)
	for side: float in [-1.0, 1.0]:
		Build.part(m.body, Build.block(Vector3(0.05, s.y, s.z), 0.01), edge, Vector3(side * (s.x * 0.5 - 0.025), 0, 0))
	Build.part(m.body, Build.block(Vector3(s.x - 0.006, 0.05, s.z - 0.006), 0.01), edge, Vector3(0, s.y * 0.5 - 0.028, 0))
	Build.part(m.body, Build.block(Vector3(s.x + 0.006, 0.08, s.z + 0.006), 0.01), Build.paint("b98a25", 0.2, 0.7), Vector3(0, 0.037 - s.y * 0.5, 0))
	var ribs := maxi(roundi(s.x / 0.72), 1)
	for i in range(1, ribs):
		Build.part(m.body, Build.block(Vector3(0.07, s.y - 0.12, s.z * 0.8), 0.012), sheet, Vector3((float(i) / ribs - 0.5) * s.x, 0.02, 0))
	if s.x > 1.0:
		for x: float in [-0.35, 0.35]:
			# A handle on two feet, on the side that is seen
			Build.part(m.body, Build.tube(0.012, 0.012, 0.22), edge, Vector3(x, -0.35, -0.07), Vector3(0, 0, 90))
			for foot: float in [-0.1, 0.1]:
				Build.part(m.body, Build.tube(0.01, 0.01, 0.06), edge, Vector3(x + foot, -0.35, -0.04), Vector3(90, 0, 0))

## Two windows' width of station wall back to back: glass, a solid middle for the cards, and a doorway.
func _wall() -> void:
	var wall := StaticBody3D.new()
	wall.name = "GlassWall"
	wall.collision_layer = Layers.WORLD
	wall.collision_mask = 0
	add_child(wall)
	var glass := StaticBody3D.new()
	glass.name = "Glass"
	glass.collision_layer = Layers.WORLD
	glass.collision_mask = 0
	# They point through it.
	glass.add_to_group(&"pane")
	add_child(glass)
	for part: Array in [["wall_window", -18.0], ["wall_concrete", -14.0], ["wall_open", -10.0]]:
		for turn: float in [0.0, 180.0]:
			var m := MeshInstance3D.new()
			m.mesh = load(KIT % part[0])
			# A hair lower than the station's own walls, which it meets
			m.position = Vector3(part[1], LO.y - 0.0055, WALL)
			m.rotation_degrees.y = turn
			wall.add_child(m)
	for box: Array in [
			[-20.0, -16.0, 0.0, 0.92], [-20.0, -16.0, 3.08, 4.0], [-20.0, -19.6, 0.92, 3.08], [-16.4, -16.0, 0.92, 3.08],
			[-16.0, -10.8, 0.0, 4.0], [-9.2, -8.0, 0.0, 4.0], [-10.8, -9.2, 3.2, 4.0]]:
		_box(wall, box[0], box[1], box[2], box[3], 0.5)
	_box(glass, -19.6, -16.4, 0.92, 3.08, 0.2)

func _box(body: StaticBody3D, x0: float, x1: float, y0: float, y1: float, thick: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(x1 - x0, y1 - y0, thick)
	shape.shape = box
	shape.position = Vector3((x0 + x1) * 0.5, LO.y + (y0 + y1) * 0.5, WALL)
	body.add_child(shape)

## The sliding door is a pane in a steel frame.
func _glaze(m: Mover) -> void:
	m.body.add_to_group(&"pane")
	for child in m.body.get_children():
		if child is MeshInstance3D:
			child.queue_free()
	var steel := Build.paint("4a5a66", 0.7, 0.45)
	var s := m.size
	for side: float in [-1.0, 1.0]:
		Build.part(m.body, Build.block(Vector3(0.1, s.y, s.z), 0.01), steel, Vector3(side * (s.x * 0.5 - 0.05), 0, 0))
	for y: float in [-s.y * 0.5 + 0.12, -0.5, s.y * 0.5 - 0.06]:
		Build.part(m.body, Build.block(Vector3(s.x - 0.2, 0.24 if y < -1.0 else 0.1, s.z * 0.9), 0.01), steel, Vector3(0, y, 0))
	Build.part(m.body, Build.block(Vector3(s.x - 0.2, s.y - 0.1, 0.02), 0.002), load("res://world/materials/glass.tres"))
	Build.part(self, Build.block(Vector3(3.7, 0.1, 0.12), 0.01), steel, Vector3(-10.9, LO.y + 3.27, WALL + 0.34))

func _begin() -> void:
	_fight = get_node_or_null(^"../TunnelFight") as EncounterZone
	breaker = get_node_or_null(^"../BreakerTunnel") as Breaker
	if breaker:
		if Game.flag(breaker.flag) or Coop.cleared():
			valves.done = true
		else:
			breaker.needs_flag = SOLVED
			breaker.locked_text = "The main pipe is flooded"

func _solved() -> void:
	Game.set_flag(SOLVED)

## Somebody who is up, on one side: -1 north with the cards, 1 south with the wheels. By the doorway they must be well clear
## of it. Along the rest of the wall whoever reads a card has their nose to it, and is on this side of it all the same.
func _half(side: float) -> bool:
	for p in Pair.players():
		var at := p.global_position
		if at.x > LO.x and at.x < HI.x and at.y > LO.y - 0.5 and at.y < HI.y - 1.0 and at.z > LO.z and at.z < HI.z \
				and (at.z - WALL) * side > (0.7 if at.x > DOORWAY.x and at.x < DOORWAY.y else HALF_WALL):
			return true
	return false

func _physics_process(_delta: float) -> void:
	if Coop.guest:
		return
	# Not in the middle of the tunnel's fight. Won it need not be: who falls in here with it still behind them comes back
	# to the checkpoint in this room, and there it is neither won nor running.
	var both: bool = _half(-1.0) and _half(1.0) and not (is_instance_valid(_fight) and _fight.running)
	door.wanted = valves.done or not both
	valves.sealed = both and not valves.done and door.t <= 0.0
	for c in covers:
		c.wanted = valves.done or valves.sealed
	# At once, and also if somebody tries a wheel meanwhile: it is no use after the wheels.
	if Coop.together() and valves.sealed and not valves.is_routed and covers.all(func(c: Mover) -> bool: return c.is_open()):
		Story.direct(CARDS_LINE, true)
	else:
		Story.cancel(CARDS_LINE)
	# With nobody at the other end there is nobody to ask.
	if not valves.done and Coop.tale.stranded(AABB(LO, HI - LO).grow(0.5)):
		valves.done = true
		_solved()
