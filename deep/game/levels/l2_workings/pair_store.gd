class_name PairStore extends Node3D
# The Timber Store for two (group coop_only): the stair to the upper deck has come down, and so has the ladder. What goes up is
# the ore hoist: a cage on one end of a chain, a skip on the other. The cage hangs at the deck, for the skip is the heavier.
# One hangs on its ring and is the weight that brings it down, the other gets on; then the hopper chain fills the skip.
# Whoever is up hauls the other up. The course's room is levels/coop_test/room_5.gd.

const QUIET := &"l2_store_quiet"
const DECK := 5.43
## The cage comes up level with the end of the short deck.
const CAGE := Vector3(-67.74, 0, 36)
const SKIP := Vector3(-73.5, 0, 36)
## Where the hopper's chain hangs: too far from the cage for one to be in both places, and in sight of the hatch.
const CHAIN := Vector3(-75.4, 1.35, 40.2)
const OVER := 3.35
## The hatch in the skip's side, low in the wall, and its lip, seen from the skip. The ore runs out until it lies no higher than the sill.
const HATCH := Rect2(-0.8, 0.32, 0.5, 0.24)
const LIP := Vector3(-0.55, 0.3, 1.44)
const RUNS_OUT := Vector3(0, 0, 0.5)
## What has run out lies here, beside the skip and not under it.
const SPILT := Vector3(-74.05, 0.0, 37.92)
const SPOUT := Vector3(-73.5, 5.98, 36.5)
const COMES_DOWN := Vector3(0, -0.8, -0.45)
## Both have been up, or one who plays on alone: the ladder is down, and stays down.
const LADDER := &"l2_store_ladder"
## At a gap in the long deck's rail, away from where one hauls the other up.
const RUNGS := Vector3(-71.5, 0, 26.16)
const HALL := AABB(Vector3(-82, -1, 23), Vector3(21, 9.5, 28))

var lift: CounterLift
var chain: Interactable

var _puzzled := 0.0
var _waiting := 0.0
var _leak: OreStream
var _pour: OreStream
var _lit: OmniLight3D
var _drawn_up: Node3D
var _been_up := {}

func _ready() -> void:
	lift = CounterLift.new()
	lift.name = "Lift"
	lift.position = CAGE
	lift.other = SKIP - CAGE
	lift.rise = DECK
	lift.deck = Vector3(2.5, 0.2, 2.5)
	lift.ring_at = Vector3(0, 0.42, 1.75)
	lift.over = OVER
	lift.needs_flag = QUIET
	lift.alone_after = CoopTale.ALONE
	lift.ore_edge = 0.56
	lift.ore_crown = 0.86
	lift.ore_falls = 0.7
	add_child(lift)
	_dress_cage()
	_dress_skip()
	_wheels()
	_hopper()
	_broken_stair()
	_drawn_up = _ladder_drawn_up()
	Game.flag_changed.connect(func(id: StringName, value: Variant) -> void:
		if id == LADDER and value:
			_let_down())
	if Game.flag(LADDER) or Game.flag(&"l2_fuse_timber"):
		_let_down(true)

func _process(delta: float) -> void:
	chain.enabled = lift.awake()
	_lit.light_energy = 2.2 if lift.awake() else 0.0
	var skip := lift.skip.get_global_transform_interpolated()
	var left := lift.ore_seen - CounterLift.LOW
	_leak.pour(skip * LIP, RUNS_OUT, SPILT.y + 0.15, clampf(left / 0.3, 0.15, 1.0) if left > 0.02 and lift.awake() else 0.0, delta)
	_pour.pour(SPOUT, COMES_DOWN, skip.origin.y + 0.08 + lift.ore_crown * lift.level(), 1.0 if lift.pouring() else 0.0, delta)

## Tully, when nothing has come of it for a while.
func _advise(delta: float) -> void:
	var here := lift.awake() and Coop.players().any(func(p: Player) -> bool: return HALL.has_point(p.global_position))
	var up := Coop.players().any(func(p: Player) -> bool: return HALL.has_point(p.global_position) and p.global_position.y > DECK - 0.5)
	if Coop.host and not Game.flag(LADDER):
		_mind_ladder()
	var line := CoopLine.current
	var hooked := line != null and lift.ring.key() in line.ends
	_puzzled = _puzzled + delta if here and not up and not hooked and lift.p > 0.9 else 0.0
	_waiting = _waiting + delta if here and lift.p < 0.1 and lift.weights().x > 0.5 and lift.ore < 1.0 else 0.0
	Pair.hear(&"d2_store_two", _puzzled > 90.0)
	Pair.hear(&"d2_hoist_two", _waiting > 60.0)

# ---- the way back up ----------------------------------------------------

func _mind_ladder() -> void:
	for p in Coop.players():
		if _stands_up_there(p):
			_been_up[Pair.slot_of(p)] = true
	# Alone for as long as it takes the hoist to mind itself
	if _been_up.size() > 1 or _been_up and lift._alone >= CoopTale.ALONE:
		Game.set_flag(LADDER)

func _stands_up_there(p: Player) -> bool:
	var on_cage := lift.cage.to_local(p.global_position)
	return HALL.has_point(p.global_position) and p.global_position.y > DECK - 0.2 and Pair.grounded(p) and maxf(absf(on_cage.x), absf(on_cage.z)) > 1.5

func _ladder_drawn_up() -> Node3D:
	var steel := Build.paint("6a6f72", 0.85, 0.45)
	var out := Build.joint(self, "LadderDrawnUp", RUNGS + Vector3(0, DECK - 0.9, 0))
	for x: float in [-0.26, 0.26]:
		Build.part(out, Build.tube(0.022, 0.022, 5.6, 8), steel, Vector3(x, 2.8, -0.08))
	for i in 17:
		Build.part(out, Build.tube(0.016, 0.016, 0.52, 8), steel, Vector3(0, 0.2 + i * Ladder.GAP, -0.08), Vector3(0, 0, 90))
	return out

## From now on nobody needs the hoist to come back.
func _let_down(at_once := false) -> void:
	if not _drawn_up:
		return
	var stowed := _drawn_up
	_drawn_up = null
	if not at_once:
		Sfx.play(&"metal_groan", stowed.global_position, -4.0)
		await create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(stowed, "position:y", 0.0, 0.9).finished
		Sfx.play(&"spanner_hit_metal", RUNGS, 2.0)
	stowed.queue_free()
	var ladder := Ladder.new()
	ladder.name = "StoreLadder"
	ladder.size = Vector3(1.0, 5.6, 0.7)
	ladder.position = RUNGS
	add_child(ladder)

func _plain(body: Node3D) -> void:
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", false, false):
		m.hide()

func _dress_cage() -> void:
	_plain(lift.cage)
	lift.cage.set_meta(&"surface", &"wood")
	var steel := Build.paint("3f474c", 0.7, 0.5)
	var yellow := Build.paint("b98a25", 0.3, 0.7)
	var wood: Material = load("res://world/materials/mat_timber.tres")
	var d := lift.deck
	for i in 7:
		Build.part(lift.cage, Build.block(Vector3(d.x / 7.0 - 0.015, 0.07, d.z - 0.1), 0.01), wood, Vector3((i + 0.5) / 7.0 * d.x - d.x * 0.5, 0.065, 0))
	for s: float in [-0.5, 0.5]:
		Build.part(lift.cage, Build.block(Vector3(d.x, 0.2, 0.09), 0.01), yellow, Vector3(0, 0, s * (d.z - 0.09)))
		Build.part(lift.cage, Build.block(Vector3(0.09, 0.18, d.z - 0.18), 0.01), steel, Vector3(s * (d.x - 0.09), -0.01, 0))
		# A hoop over it, to hang by: at the two sides, so that both ends stay open
		for x: float in [-0.5, 0.5]:
			Build.part(lift.cage, Build.block(Vector3(0.07, 2.5, 0.07), 0.01), steel, Vector3(x * 1.3, 1.3, s * (d.z - 0.09)))
		Build.part(lift.cage, Build.block(Vector3(1.37, 0.07, 0.07), 0.01), steel, Vector3(0, 1.1, s * (d.z - 0.09)))
		Build.part(lift.cage, Build.block(Vector3(1.37, 0.1, 0.1), 0.01), steel, Vector3(0, 2.55, s * (d.z - 0.09)))
	Build.part(lift.cage, Build.block(Vector3(0.12, 0.12, d.z), 0.01), steel, Vector3(0, 2.62, 0))
	# Out to the ring
	Build.part(lift.cage, Build.block(Vector3(0.1, 0.1, 0.62), 0.01), steel, Vector3(0, 0.42, d.z * 0.5 + 0.22))
	_lit = CoopKit.lamp(lift.cage, lift.ring_at + Vector3(0, -0.35, 0.5), "ffc070", 5.0, 0.0)

func _dress_skip() -> void:
	_plain(lift.skip)
	var rust: Material = load("res://world/materials/mat_rust.tres")
	var steel := Build.paint("3f474c", 0.7, 0.5)
	var d := lift.deck
	Build.part(lift.skip, Build.block(Vector3(d.x, 0.16, d.z), 0.02), rust, Vector3(0, 0, 0))
	for s: float in [-0.5, 0.5]:
		Build.part(lift.skip, Build.block(Vector3(0.07, 0.75, d.z - 0.14), 0.01), rust, Vector3(s * (d.x - 0.07), 0.42, 0))
		Build.part(lift.skip, Build.block(Vector3(d.x + 0.05, 0.08, 0.12), 0.01), steel, Vector3(0, 0.82, s * (d.z - 0.07)))
		Build.part(lift.skip, Build.block(Vector3(0.12, 0.08, d.z - 0.2), 0.01), steel, Vector3(s * (d.x - 0.07), 0.82, 0))
	Build.part(lift.skip, Build.block(Vector3(d.x, 0.75, 0.07), 0.01), rust, Vector3(0, 0.42, -0.5 * (d.z - 0.07)))
	# The side with the hatch in it, round the hole
	for r: Rect2 in [Rect2(-d.x * 0.5, 0.045, HATCH.position.x + d.x * 0.5, 0.75), Rect2(HATCH.end.x, 0.045, d.x * 0.5 - HATCH.end.x, 0.75),
			Rect2(HATCH.position.x, 0.045, HATCH.size.x, HATCH.position.y - 0.045), Rect2(HATCH.position.x, HATCH.end.y, HATCH.size.x, 0.795 - HATCH.end.y)]:
		Build.part(lift.skip, Build.block(Vector3(r.size.x, r.size.y, 0.07), 0.004), rust, Vector3(r.get_center().x, r.get_center().y, 0.5 * (d.z - 0.07)))
	# The slings, to one eye
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			var a := Vector3(x * (d.x - 0.1), 0.8, z * (d.z - 0.1))
			var b := Vector3(0, 2.6, 0)
			var sling := Build.joint(lift.skip, "Sling", (a + b) * 0.5)
			sling.basis = Basis.looking_at(b - a, Vector3.RIGHT)
			Build.part(sling, Build.tube(0.018, 0.018, a.distance_to(b)), Build.paint("2b2b2b", 0.8, 0.5), Vector3.ZERO, Vector3(90, 0, 0))
	_hatch(rust, steel)

## Worn, and hanging by one hinge: here the ore runs out for as long as it lies above the sill.
func _hatch(rust: Material, steel: Material) -> void:
	var z := lift.deck.z * 0.5
	var hole := Vector3(HATCH.get_center().x, HATCH.get_center().y, z)
	for s: float in [-0.5, 0.5]:
		Build.part(lift.skip, Build.block(Vector3(0.06, HATCH.size.y + 0.12, 0.05), 0.01), steel, hole + Vector3(s * (HATCH.size.x + 0.06), 0, 0.01))
		Build.part(lift.skip, Build.block(Vector3(HATCH.size.x + 0.1, 0.05, 0.05), 0.01), steel, hole + Vector3(0, s * (HATCH.size.y + 0.05), 0.01))
	Build.part(lift.skip, Build.block(Vector3(HATCH.size.x, 0.02, 0.24), 0.005), rust, hole + Vector3(0, -HATCH.size.y * 0.5 - 0.03, 0.1), Vector3(12, 0, 0))
	# Its door, off the lower hinge
	var door := Build.joint(lift.skip, "Hatch", Vector3(HATCH.end.x + 0.03, HATCH.end.y, z + 0.05), Vector3(-6, 24, -38))
	Build.part(door, Build.block(Vector3(HATCH.size.x + 0.04, HATCH.size.y + 0.05, 0.03), 0.008), rust, Vector3(HATCH.size.x * 0.5, -HATCH.size.y * 0.5, 0))
	Build.part(door, Build.block(Vector3(HATCH.size.x - 0.06, 0.04, 0.03), 0.008), steel, Vector3(HATCH.size.x * 0.5, -HATCH.size.y * 0.5, 0.025))
	Build.part(self, Ore.heap(Vector2(0.72, 0.62), 0.0, 0.34, 4), Ore.look(), SPILT).create_trimesh_collision()
	_leak = _stream("Leak", 0.34, 1.25)
	_pour = _stream("Pour", 0.75, 2.8)

func _stream(id: String, width: float, lumps: float) -> OreStream:
	var out := OreStream.new()
	out.name = id
	out.width = width
	out.lumps = lumps
	add_child(out)
	return out

func _physics_process(delta: float) -> void:
	_advise(delta)

func _wheels() -> void:
	var top := DECK + OVER
	var steel := Build.paint("3f474c", 0.7, 0.5)
	Build.part(self, Build.block(Vector3(CAGE.x - SKIP.x + 2.4, 0.34, 0.3), 0.02), load("res://world/materials/mat_timber.tres"), Vector3((CAGE.x + SKIP.x) * 0.5, top + 0.45, CAGE.z))
	for at: Vector3 in [CAGE, SKIP]:
		Build.part(self, Build.tube(0.24, 0.24, 0.1), steel, Vector3(at.x, top + 0.04, at.z), Vector3(90, 0, 0))
		Build.part(self, Build.block(Vector3(0.08, 0.5, 0.16), 0.01), steel, Vector3(at.x, top + 0.2, at.z))
		# Up to the rock
		Build.part(self, Build.block(Vector3(0.2, 2.4, 0.2), 0.02), load("res://world/materials/mat_timber.tres"), Vector3(at.x, top + 1.7, at.z))
	# The run between them, so that one sees they are one
	Build.part(self, Build.tube(0.03, 0.03, CAGE.x - SKIP.x, 6), Build.paint("8f9599", 0.9, 0.4), Vector3((CAGE.x + SKIP.x) * 0.5, top + 0.26, CAGE.z), Vector3(0, 0, 90))

func _hopper() -> void:
	var rust: Material = load("res://world/materials/mat_rust.tres")
	var steel := Build.paint("3f474c", 0.7, 0.5)
	var at := Vector3(SKIP.x, 7.3, SKIP.z + 2.35)
	Build.part(self, Build.block(Vector3(2.2, 1.5, 1.7), 0.03), rust, at)
	Build.part(self, Build.block(Vector3(2.3, 0.1, 1.8), 0.01), steel, at + Vector3(0, 0.75, 0))
	# Its spout leans over the skip
	Build.part(self, Build.block(Vector3(0.9, 0.08, 1.7), 0.01), rust, at + Vector3(0, -1.0, -1.05), Vector3(-28, 0, 0))
	for s: float in [-1.0, 1.0]:
		Build.part(self, Build.block(Vector3(0.06, 0.4, 1.7), 0.01), rust, at + Vector3(s * 0.45, -0.84, -1.05), Vector3(-28, 0, 0))
		Build.part(self, Build.block(Vector3(0.14, 2.6, 0.14), 0.01), steel, at + Vector3(s * 0.95, 1.9, 0.4))
	# The chain: from the hopper's gate along the roof, and down to where a hand gets at it
	var link := Build.paint("8f9599", 0.9, 0.4)
	var a := at + Vector3(-1.1, -0.5, 0.4)
	var b := Vector3(CHAIN.x, 7.2, CHAIN.z)
	var run := Build.joint(self, "ChainRun", (a + b) * 0.5)
	run.basis = Basis.looking_at(b - a, Vector3.UP)
	Build.part(run, Build.tube(0.02, 0.02, a.distance_to(b), 6), link, Vector3.ZERO, Vector3(90, 0, 0))
	Build.part(self, Build.tube(0.13, 0.13, 0.06), steel, b, Vector3(90, 40, 0))
	Build.part(self, Build.block(Vector3(0.08, 3.3, 0.08), 0.01), steel, b + Vector3(0, 1.55, 0))      # up to the rock
	Build.part(self, Build.tube(0.02, 0.02, b.y - CHAIN.y - 0.1, 6), link, Vector3(CHAIN.x, (b.y + CHAIN.y) * 0.5 + 0.05, CHAIN.z))
	chain = Interactable.new()
	chain.name = "HopperChain"
	chain.verb = "to pull the hopper chain"
	chain.hold_time = 0.3
	chain.extra_reach = 0.4
	chain.position = CHAIN
	Build.part(chain, Build.tube(0.09, 0.09, 0.03), Build.paint("a03224", 0.4, 0.5, 0.2), Vector3.ZERO, Vector3(90, 0, 0))
	add_child(chain)
	chain.used.connect(func(p: Player) -> void: lift.ask(&"fill", Pair.slot_of(p)))
	CoopKit.lamp(self, CHAIN + Vector3(-0.5, 0.9, 0.2), "ffd9a0", 4.5, 1.2)

## What is left of the way up: a few treads at the bottom, a stringer that hangs from the top.
func _broken_stair() -> void:
	var yellow := Build.paint("b98a25", 0.3, 0.7)
	var steel := Build.paint("3f474c", 0.7, 0.5)
	for s: float in [-1.0, 1.0]:
		_beam(Vector3(-78.4, DECK - 0.1, 49 + s), Vector3(-77.0 + s * 0.3, DECK - 1.5 - s * 0.35, 49 + s * 0.9), yellow)
		_beam(Vector3(-68.4, 0.05, 49 + s), Vector3(-70.2, 1.0, 49 + s), yellow)
		_beam(Vector3(-71.0, 0.1, 49 + s * 0.8), Vector3(-75.4, 0.35 + s * 0.12, 49.6 + s * 0.5), yellow)
	for i in 4:
		Build.part(self, Build.block(Vector3(0.3, 0.05, 2.0), 0.01), steel, Vector3(-68.7 - i * 0.37, 0.2 * (i + 1), 49.0))
	for i in 5:
		Build.part(self, Build.block(Vector3(0.3, 0.05, 1.9), 0.01), steel, Vector3(-71.3 - i * 0.8, 0.12 + 0.1 * (i % 3), 49.2 + 0.2 * (i % 2)), Vector3(10.0 * (i % 3) - 8.0, 14.0 * i, 6.0 * (i % 2)))
	# The four that still stand carry somebody, as the stair did
	var stump := StaticBody3D.new()
	stump.collision_layer = Layers.WORLD
	stump.collision_mask = 0
	var shape := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for z: float in [48.0, 50.0]:
		points.append_array([Vector3(-68.4, 0.02, z), Vector3(-69.96, 0.83, z), Vector3(-70.0, 0.0, z)])
	slope.points = points
	shape.shape = slope
	stump.add_child(shape)
	add_child(stump)

func _beam(a: Vector3, b: Vector3, paint: Material) -> void:
	var m := Build.part(self, Build.block(Vector3(0.06, 0.26, a.distance_to(b) + 0.05), 0.01), paint, (a + b) * 0.5)
	m.basis = Basis.looking_at(b - a, Vector3.UP)
