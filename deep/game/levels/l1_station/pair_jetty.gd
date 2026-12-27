class_name PairJetty extends Node3D
# The jetty for two (group coop_only): the middle hangs in its towers, and what lets it down is under the end of the near
# half, where only somebody on the Line can reach it. Stands in the level's own space. The course's first lesson of the
# Line is the same thing indoors: levels/induction/line.gd.

const DECK := preload("res://world/kit/jetty_deck.res")
## The end of the near half, and the start of the far one.
const LIP := 70.0
const FAR := 59.6
## It stops short of this side, so that whoever hangs there can still be hauled up past it.
const STEP := 1.2
const HIGH := 5.4
const X := 2.0
## Tully, at work on the Nellie's stern, and how near somebody comes to be spoken to.
const TULLY := Vector3(7.2, 0.0, 79.2)
const EARSHOT := 8.0
const SEA := -2.2
const COLOUR := "4a4038"
## What the span hangs on: from the wheel on its tower, over the lip and down to the release. It leads the eye there.
const WHEEL := Vector3(3.1, 6.3, LIP - STEP + 0.12)
const FAIRLEAD := Vector3(2.7, 0.1, LIP - 0.03)

var taken: Latch
var release: Latch
var span: Mover
var catchers: Array[FallCatcher] = []

var _coil: Node3D
var _chain: LinkChain
var _lamp: OmniLight3D
var _bulb: MeshInstance3D

func _ready() -> void:
	_span()
	taken = _latch("TakeLine", Vector3(3.66, 1.0, 80.0), -90.0, "to take the Line", 0.4)
	taken.thrown.connect(_hand_out)
	_coil = Build.joint(self, "Coil", Vector3(3.64, 0.62, 80.0), Vector3(0, 0, 90))
	for i in 4:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.17
		ring.outer_radius = 0.2
		Build.part(_coil, ring, Build.paint("8a6a3a", 0.0, 0.9), Vector3(0, i * 0.028, 0))
	# Longer than it takes to fall past it.
	release = _latch("Release", Vector3(2.7, -0.95, LIP + 0.5), 180.0, "to let the bridge down", 1.2)
	release.thrown.connect(func() -> void:
		span.open()
		_let_run()
		_hand_out())
	_part(Vector3(2.7, -0.6, LIP + 0.6), Vector3(0.34, 1.06, 0.08))
	_lead()
	# Until the way is there, the sea gives everybody back. Nobody wades ashore past it.
	_catch(Vector3(3.0, SEA - 0.4, 81.0), Vector3(66.0, 3.0, 30.0))
	catchers[0].spares_line = true
	_catch(Vector3(3.0, SEA + 0.1, 61.5), Vector3(66.0, 3.0, 9.0))
	_begin.call_deferred()

func _begin() -> void:
	if Coop.guest or not Coop.cleared():
		return
	taken.take(true, true)
	release.take(true, true)
	span.take([true, 1.0], true)

func _span() -> void:
	var length := LIP - STEP - FAR
	span = Mover.new()
	span.name = "Span"
	span.size = Vector3(3.7, 0.3, length)
	span.position = Vector3(X, HIGH - 0.2, FAR + length * 0.5)
	span.travel = Vector3(0, -HIGH, 0)
	span.seconds = 5.0
	add_child(span)
	(span.body.find_children("*", "MeshInstance3D", true, false)[0] as Node3D).hide()
	for side: float in [-0.25, 0.25]:
		var deck := MeshInstance3D.new()
		deck.mesh = DECK
		deck.scale = Vector3(0.925, 1.0, length / 8.0)
		deck.position = Vector3(0, 0.15, side * length)
		span.body.add_child(deck)
	# Two towers it goes up and down in, each a pair of posts and a beam, with its chains.
	for z: float in [FAR + 0.5, LIP - STEP - 0.4]:
		for x: float in [X - 2.15, X + 2.15]:
			_part(Vector3(x, 0.4, z), Vector3(0.26, 12.4, 0.26), true)
			var chain := Build.part(span.body, Build.tube(0.018, 0.018, 1.0), Build.paint("2b2b2b", 0.8, 0.5), Vector3(signf(x - X) * 1.78, 0.65, z - span.position.z))
			chain.name = "Chain"
		_part(Vector3(X, 6.5, z), Vector3(4.7, 0.3, 0.3))

## The chain that holds the span up, and the lamp by the release. From above there are the chain going over the edge and a
## light where it goes; what is at its end can be seen only from beyond the lip.
func _lead() -> void:
	var iron := Build.paint("3a3532", 0.7, 0.6)
	_part(Vector3(WHEEL.x, WHEEL.y + 0.06, WHEEL.z - 0.2), Vector3(0.07, 0.2, 0.5))
	Build.part(self, Build.tube(0.1, 0.1, 0.05), iron, WHEEL + Vector3(0, 0.02, 0), Vector3(0, 0, 90))
	Build.part(self, Build.tube(0.055, 0.055, 0.16), iron, FAIRLEAD - Vector3(0, 0.05, 0), Vector3(0, 0, 90))
	Build.part(self, Build.block(Vector3(0.24, 0.05, 0.16), 0.01), iron, FAIRLEAD + Vector3(0, -0.09, 0.08))
	# Along the beam to the two that the span itself hangs on.
	for x: float in [X - 1.78, X + 1.78]:
		LinkChain.make(self, "Tie").lay(PackedVector3Array([Vector3(x, WHEEL.y - 0.1, LIP - STEP - 0.22), Vector3(WHEEL.x, WHEEL.y + 0.1, WHEEL.z - 0.1)]))
	_chain = LinkChain.make(self, "Lead")
	_chain.lay(PackedVector3Array([WHEEL, FAIRLEAD, FAIRLEAD + Vector3(0, -0.4, 0.3), release.position + Vector3(0, 0.16, -0.04)]))
	_bulb = Build.part(self, Build.ball(Vector3(0.1, 0.14, 0.1)), Build.paint("ffd9a0", 0.0, 0.4, 5.0), Vector3(2.32, -0.42, LIP + 0.5))
	_part(Vector3(2.42, -0.3, LIP + 0.54), Vector3(0.3, 0.1, 0.12))
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(2.5, -0.35, LIP - 0.3)
	_lamp.light_color = Color("ffcf94")
	_lamp.omni_range = 7.0
	_lamp.light_energy = 4.0
	add_child(_lamp)

## Let go, it runs up over the wheel and hangs there; the lamp has done its work.
func _let_run() -> void:
	_lamp.light_energy = 0.5
	_bulb.material_override = Build.paint("6b5a44", 0.0, 0.5)
	create_tween().tween_method(_hang, 0.0, 1.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func _hang(done: float) -> void:
	_chain.lay(PackedVector3Array([WHEEL, WHEEL + (FAIRLEAD.lerp(WHEEL + Vector3(0, -1.3, 0), done) - WHEEL)]))

func _part(at: Vector3, size: Vector3, solid := false) -> void:
	Build.part(self, Build.block(size, 0.02), Build.paint(COLOUR, 0.0, 0.9), at)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.set_meta(&"surface", &"wood")
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		body.position = at
		add_child(body)

func _latch(id: String, at: Vector3, turn: float, verb: String, hold: float) -> Latch:
	var l := Latch.new()
	l.name = id
	l.position = at
	l.rotation_degrees.y = turn
	l.verb = verb
	l.hold_time = hold
	add_child(l)
	return l

func _catch(at: Vector3, size: Vector3) -> void:
	var c := FallCatcher.new()
	c.name = "Sea%d" % catchers.size()
	c.position = at
	c.size = size
	c.spares_hanging = true
	for z in range(72, 89, 4):
		c.spots.append(to_global(Vector3(X, 0, z)))
	c.spots.append(to_global(Vector3(X, -0.18, 56.5)))
	add_child(c)
	catchers.append(c)

## Both get it, on each machine, from here to the end of the story.
func _hand_out() -> void:
	_coil.hide()
	Game.set_flag(CoopTools.HAVE_LINE)

func _physics_process(_delta: float) -> void:
	for c in catchers:
		c.set_physics_process(not span.is_open())
	Pair.hear(&"d1_span", not taken.on and not release.on and Pair.players().any(func(p: Player) -> bool: return p.global_position.distance_to(TULLY) < EARSHOT), true)
	# Until they have worked out who does what.
	Pair.hear(&"d1_line", taken.on and not release.on and not Pair.players().any(func(p: Player) -> bool:
		var tool := LineTool.of(p)
		return tool and tool.hanging))
	# With nobody to hold the other end there is no other way down.
	if not release.on and Coop.tale.stranded(AABB(Vector3(-15, -8, 57), Vector3(40, 20, 50))):
		release.take(true, false)
