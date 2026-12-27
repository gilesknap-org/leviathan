class_name PairShaft extends Node3D
# The Window Cleaner in the upper shaft, for two (group coop_only): the stair from the overlook has fallen. A works
# cradle hangs deep in the shaft on its counterweight, and three latches hold it there. One braces above and is the
# winch, the other hangs and is the jib. With all three thrown the cradle comes up level with the first landing; the one
# on the Line swings on to it, braces, and the other steps into nothing. Once both are below, a ladder leads up again
# (shaft_ladder.gd). The course's room is levels/coop_test/room_1.gd.

## The cradle has been fetched up. Not l1_shaft: that only says somebody has set foot in here.
const SOLVED := &"l1_cradle"
## The edge of the overlook, where pair.py leaves the rail out.
const LIP := -66.0
## The cradle's deck when it is up, level with the first landing: from here to there. A gangway joins it to the landing,
## clear of the ladder to the shrine.
const LO := Vector3(-5.2, -4, -73.9)
const HI := Vector3(2.4, -4, -68.4)
const GANG_LO := Vector3(-7.75, -4, -73.9)
const GANG_HI := Vector3(-5.2, -4, -72.15)
## Before that it hangs over the shrine's deck.
const DROP := 7.3
const BEAM := 4.4
## Where one stands past the shaft door with the stair gone.
const LEDGE := AABB(Vector3(-12, -1, -67), Vector3(26, 4, 7))

## Position and turn of each latch, lowest last. The third is in under the lip: the Line bends, and hauling pulls inwards.
const LATCHES := [[Vector3(-4.8, -3.2, -67.4), 90.0], [Vector3(4.2, -5.6, -67.4), -90.0], [Vector3(-0.6, -7.4, -64.75), 180.0]]

var latches: Array[Latch] = []
var cradle: Mover
var way_up: ShaftLadder
var catchers: Array[FallCatcher] = []
## Where the sense leads: to each latch still held, and to the gallery only then.
var _marks: Array[ObjectiveMarker] = []

var _ropes: Array[Node3D] = []

func _ready() -> void:
	for i in LATCHES.size():
		var l := Latch.new()
		l.name = "Latch%d" % (i + 1)
		l.verb = "to release this latch"
		l.hold_time = 0.45
		l.extra_reach = 0.3
		l.position = LATCHES[i][0]
		l.rotation_degrees.y = LATCHES[i][1]
		add_child(l)
		l.thrown.connect(_on_latch)
		latches.append(l)
		var mark := ObjectiveMarker.new()
		mark.name = "MarkLatch%d" % (i + 1)
		mark.active = false
		mark.position = LATCHES[i][0]
		add_child(mark)
		_marks.append(mark)
		var back := l.basis * Vector3(0, 0, -1)
		Build.part(self, Build.block(Vector3(0.5, 0.8, 0.06), 0.01), Build.paint("b98a25", 0.3, 0.7), l.position + back * 0.13, Vector3(0, l.rotation_degrees.y, 0))
		# The first two hang on posts from the overlook, the third stands out from the rock
		var at := l.position + back * 0.22
		if i < 2:
			_beam(Vector3(at.x, -0.12, at.z), at + Vector3.DOWN * 0.5, 0.12 if i == 0 else 0.17)
			_beam(Vector3(clampf(at.x, -3.5, 7.5), -0.12, LIP), Vector3(at.x, -0.12, at.z))
		else:
			_beam(at, at + back * 2.7)
		CoopKit.lamp(self, l.position - back * 0.8 + Vector3.UP * 0.9, "ffd9a0", 5.0, 1.4)
	_cradle()
	way_up = ShaftLadder.new()
	way_up.name = "WayUp"
	way_up.room = self
	add_child(way_up)
	# Beside the shrine and its ladder, low enough that nobody stays on the cradle while it hangs; over the shrine, too high for whoever
	# jumps there; and another under everything
	_catch_in(Vector3(-8, -9.9, -89.5), Vector3(16, -8.9, -72.5))
	_catch_in(Vector3(-5.2, -9.9, -72.5), Vector3(16, -8.9, -68.5))
	_catch_in(Vector3(-1.2, -9.9, -68.5), Vector3(16, -8.9, -62.5))
	_catch_in(Vector3(-5.4, -9.3, -68.5), Vector3(-1.2, -8.3, -62.5))
	_catch_in(Vector3(-13.5, -16, -89.5), Vector3(16, -13.1, -62.5))
	# A pocket in the rock behind the shrine's ladder
	_catch_in(Vector3(-13.5, -13.1, -80), Vector3(-8.6, -10.5, -72.6))
	# Whoever let go of the Line below those, or went over the edge of the lift's balcony: down to the void, so that no ledge is left
	# to be stood on. South of the balcony, underneath it, and on either side
	_catch_in(Vector3(-13.5, -38.5, -86), Vector3(17.5, -16, -60))
	_catch_in(Vector3(-13.5, -38.5, -94.5), Vector3(17.5, -26, -86))
	_catch_in(Vector3(-13.5, -26, -94.5), Vector3(-2, -16, -86))
	_catch_in(Vector3(6, -26, -94.5), Vector3(17.5, -16, -86))
	var on := get_node_or_null(^"../MarkGallery") as ObjectiveMarker
	if on:
		on.when_flag = SOLVED
		on.refresh()
	_begin.call_deferred()

## A save made below, by one player or before the cradle had a flag of its own: nobody there is sent back up to the latches.
## Nor may it hang below when the flag says it is up: the host's save on their own keeps the flag and not the cradle.
func _begin() -> void:
	var level := Game.level as Level
	if Coop.guest or cradle.wanted or not (Game.flag(&"l1_shaft") or Coop.cleared()) or not level or not is_instance_valid(level.player):
		return
	var at := level.player.global_position
	if Coop.cleared() or Game.flag(SOLVED) or Game.flag(&"l1_gallery") or at.x < 16.0 and at.y < -3.0 and at.z < LIP - 1.0:
		for l in latches:
			l.take(true, true)
		cradle.take([true, 1.0], true)

func _catch_in(lo: Vector3, hi: Vector3) -> void:
	var c := FallCatcher.new()
	c.name = "Drop%d" % catchers.size()
	c.position = Vector3((lo.x + hi.x) * 0.5, hi.y, (lo.z + hi.z) * 0.5)
	c.size = hi - lo
	c.spares_hanging = true
	c.wait = 0.15
	c.splashes = false
	c.sound = &"player_hurt"
	for x: float in [-2.4, 0.4, 3.2, 6.0]:
		c.spots.append(Vector3(x, 0, -63.4))
	c.spots.append_array([Vector3(-9.3, -4, -72.4), Vector3(-10.2, -8, -81.8)])
	# Either side of the cart on the lift's balcony
	for x: float in [0.45, 3.5]:
		c.spots.append_array([Vector3(x, -24, -90.6), Vector3(x, -24, -88.0)])
	add_child(c)
	catchers.append(c)

func _beam(a: Vector3, b: Vector3, thick := 0.12) -> void:
	var m := Build.part(self, Build.block(Vector3(thick, thick, a.distance_to(b) + 0.1), 0.01), Build.paint("4a5055", 0.7, 0.5), (a + b) * 0.5)
	m.basis = Basis.looking_at(b - a, Vector3.RIGHT if absf((b - a).normalized().y) > 0.9 else Vector3.UP)

func _cradle() -> void:
	var size := Vector3(HI.x - LO.x, 0.3, HI.z - LO.z)
	cradle = Mover.new()
	cradle.name = "Cradle"
	cradle.size = size
	cradle.travel = Vector3(0, DROP, 0)
	cradle.position = (LO + HI) * 0.5 + Vector3.DOWN * (DROP + 0.15)
	cradle.seconds = 6.0
	add_child(cradle)
	var body := cradle.body
	(body.find_children("*", "MeshInstance3D", true, false)[0] as Node3D).hide()
	body.set_meta(&"surface", &"metal")
	var steel := Build.paint("3f474c", 0.7, 0.5)
	var yellow := Build.paint("b98a25", 0.3, 0.7)
	_boards(body, size)
	for z: float in [-0.5, 0.0, 0.5]:
		Build.part(body, Build.block(Vector3(size.x, 0.2, 0.14), 0.01), steel, Vector3(0, 0.0, z * (size.z - 0.14)))
	for i in 13:
		Build.part(body, Build.block(Vector3(0.08, 0.16, size.z - 0.006), 0.01), steel, Vector3((i / 12.0 - 0.5) * (size.x - 0.086), 0.017, 0))
	var mid := (LO + HI) * 0.5 + Vector3.DOWN * 0.15
	var gang := GANG_HI - GANG_LO
	var at := (GANG_LO + GANG_HI) * 0.5 + Vector3.DOWN * 0.15 - mid
	Build.part(body, Build.block(Vector3(gang.x, 0.05, gang.z), 0.01), load("res://world/materials/grate.tres"), at + Vector3.UP * 0.12)
	for side: float in [-0.5, 0.5]:
		Build.part(body, Build.block(Vector3(gang.x, 0.2, 0.08), 0.01), steel, at + Vector3(0, 0, side * (gang.z - 0.08)))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(gang.x + 0.1, 0.3, gang.z)
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	# Rails on the far side and the end. The near side is open, and so is the way to the landing.
	_rail(body, GANG_LO - mid + Vector3(0.1, 0, 0.04), Vector3(HI.x - 0.04, LO.y, LO.z + 0.04) - mid, yellow, steel)
	_rail(body, Vector3(HI.x - 0.04, LO.y, LO.z + 0.04) - mid, Vector3(HI.x - 0.04, LO.y, HI.z - 0.5) - mid, yellow, steel)
	_rail(body, Vector3(GANG_LO.x + 0.1, LO.y, GANG_HI.z - 0.04) - mid, Vector3(LO.x + 0.04, LO.y, GANG_HI.z - 0.04) - mid, yellow, steel)
	# Its own light, on a hook at the far corner: from the lip one sees where to
	var hook := Vector3(LO.x + 0.3, LO.y + 1.9, LO.z + 0.04) - mid
	Build.part(body, Build.block(Vector3(0.06, 1.0, 0.06), 0.01), steel, hook + Vector3(0, -0.45, 0))
	Build.part(body, Build.tube(0.09, 0.11, 0.22), load("res://world/materials/lamp_amber.tres"), hook + Vector3(0, 0.12, 0))
	CoopKit.lamp(body, hook + Vector3(0.5, 0.4, 0.7), "ffc98a", 7.5, 2.4)
	CoopKit.lamp(body, Vector3(size.x * 0.35, 1.9, 0.0), "ffd9a0", 5.0, 1.0)
	# Its two ropes, over a girder that goes from rock to rock, at the far side
	Build.part(self, Build.block(Vector3(26.2, 0.5, 0.5), 0.02), Build.paint("5a4030", 0.5, 0.8), Vector3(1.9, BEAM + 0.1, LO.z + 0.04))
	for x: float in [LO.x + 0.1, HI.x - 0.1]:
		Build.part(self, Build.tube(0.2, 0.2, 0.1), steel, Vector3(x, BEAM - 0.25, LO.z + 0.04), Vector3(90, 0, 0))
		var rope := Build.joint(self, "Rope%d" % (_ropes.size() + 1), Vector3(x, BEAM - 0.4, LO.z + 0.04))
		Build.part(rope, Build.tube(0.02, 0.02, 1.0), Build.paint("2b2b2b", 0.8, 0.5), Vector3(0, -0.5, 0))
		_ropes.append(rope)
		# A sling from each to the near corner, or it would hang by one edge
		var top := Vector3(x, LO.y + 3.2, LO.z + 0.04) - mid
		var foot := Vector3(x, LO.y - 0.1, HI.z - 0.07) - mid
		var sling := Build.joint(body, "Cable%d" % _ropes.size(), (top + foot) * 0.5)
		sling.basis = Basis.looking_at(foot - top, Vector3.UP)
		Build.part(sling, Build.tube(0.018, 0.018, top.distance_to(foot)), Build.paint("2b2b2b", 0.8, 0.5), Vector3.ZERO, Vector3(90, 0, 0))

## Planks across it, a finger apart.
func _boards(body: Node3D, size: Vector3) -> void:
	var n := roundi(size.x / 0.3)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Build.block(Vector3(size.x / n - 0.03, 0.05, size.z), 0.008)
	many.instance_count = n
	for i in n:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(((i + 0.5) / n - 0.5) * size.x, 0.125, 0)))
	var deck := MultiMeshInstance3D.new()
	deck.name = "Boards"
	deck.multimesh = many
	deck.material_override = load("res://world/materials/wood.tres")
	body.add_child(deck)

func _rail(body: Node3D, a: Vector3, b: Vector3, rail: Material, post: Material) -> void:
	var way := b - a
	var turn := Vector3(0, rad_to_deg(atan2(way.x, way.z)), 0)
	for y: float in [0.52, 1.05]:
		Build.part(body, Build.block(Vector3(0.05, 0.05, way.length()), 0.01), rail, (a + b) * 0.5 + Vector3.UP * y, turn)
	var n := ceili(way.length() / 1.5)
	for i in n + 1:
		Build.part(body, Build.block(Vector3(0.04, 1.15, 0.04), 0.005), post, a + way * i / n + Vector3.UP * 0.47)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 1.05, way.length())
	shape.shape = box
	shape.position = (a + b) * 0.5 + Vector3.UP * 0.52
	shape.rotation_degrees = turn
	body.add_child(shape)

func _on_latch() -> void:
	if latches.all(func(l: Latch) -> bool: return l.on):
		cradle.open()
		Game.set_flag(SOLVED)

func _physics_process(delta: float) -> void:
	var here: bool = Game.flag(&"l1_shaft") and not Game.flag(SOLVED)
	for i in latches.size():
		_marks[i].active = here and not latches[i].on
	var deck := cradle.position.y + cradle.body.position.y
	for rope in _ropes:
		rope.scale.y = maxf(BEAM - 0.25 - deck, 0.1)
	Pair.hear(&"d1_shaft_two", not latches.any(func(l: Latch) -> bool: return l.on) and not (CoopLine.current and CoopLine.current.strung()) and Pair.both_in(LEDGE))
	# With nobody to hold the other end there is no other way down.
	if not cradle.wanted and Coop.tale.stranded(AABB(Vector3(-16, -26, -84), Vector3(32, 30, 24))):
		for l in latches:
			if not l.on:
				l.take(true, false)
