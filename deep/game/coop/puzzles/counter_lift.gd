class_name CounterLift extends CoopPiece
# Two platforms on one chain over a sheave: a cage (at this node, starts up) and an ore skip (at `other`, starts down).
# A player weighs 1, standing on it or hanging from its ring. Ore: 1.5 full, 0.75 low; it leaks from one to the other.

signal arrived(cage_up: bool)

const FULL := 1.5
const LOW := 0.75
const LEAK := 0.052
const STILL := 0.15
## The last metre or so.
const NEAR := 0.2

@export var other := Vector3(6, 0, 0)
@export var rise := 5.4
@export var deck := Vector3(2.6, 0.2, 2.6)
## Which side the ring hangs out on.
@export var ring_at := Vector3(0, 0.5, 1.75)
## The wheels the chain runs over hang this far above the cage at its highest.
@export var over := 4.5
## It stands still until this flag is set.
@export var needs_flag := &""
## After so many seconds with no partner in the game the skip minds itself: it lets the cage down when nobody is on it, and
## takes on ore when somebody is. 0 is never.
@export var alone_after := 0.0
## How high the ore lies when it is full: at the sides, and in the middle. Nothing at the sides is a heap on an open deck.
@export var ore_edge := 0.0
@export var ore_crown := 0.8
## What the hopper lets go is seen to come down for so long before the level rises.
@export var ore_falls := 0.0

## 1 is cage up, skip down.
var p := 1.0
var speed := 0.0
var ore := FULL
## As it looks: the weight comes at once, the ore pours in.
var ore_seen := FULL
var cage: AnimatableBody3D
var skip: AnimatableBody3D
var ring: LineRing
var _heap: Node3D
var _chain: Array[MeshInstance3D] = []
var _shown := 1.0
var _pours := 0.0
var _alone := 0.0
var _stood := 0.0
## The hopper was opened as a platform came in: it fills the skip when that is there.
var _due := false

func _ready() -> void:
	super()
	cage = _platform("Cage", "6a5a3c")
	skip = _platform("Skip", "4a5055")
	ring = CoopKit.ring(cage, "Ring", "anchor", ring_at)
	ring.needs_flag = needs_flag
	Build.part(cage, Build.block(Vector3(0.12, 0.12, ring_at.z)), Build.paint("4a5055", 0.7, 0.5), Vector3(ring_at.x, 0.45, ring_at.z * 0.5))
	Build.part(skip, Build.block(Vector3(deck.x, 0.7, 0.1)), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 0.4, deck.z * 0.5))
	_heap = Build.joint(skip, "Heap", Vector3(0, 0.08, 0))
	Build.part(_heap, Ore.heap(Vector2(deck.x, deck.z) * 0.5 - Vector2.ONE * 0.06, ore_edge, ore_crown), Ore.look())
	for i in 2:
		_chain.append(Build.part(self, Build.tube(0.03, 0.03, 1.0, 6), Build.paint("8f9599", 0.9, 0.4)))
		_chain[i].name = "Cable%d" % i
	_place()

func _platform(id: String, colour: String) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = id
	body.sync_to_physics = false
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = deck
	shape.shape = box
	body.add_child(shape)
	Build.part(body, Build.block(deck, 0.03), Build.paint(colour, 0.6, 0.55))
	add_child(body)
	return body

func state() -> Variant:
	return [snappedf(p, 0.001), snappedf(ore, 0.01)]

func take(value: Variant, now: bool) -> void:
	p = value[0]
	ore = value[1]
	if now:
		_shown = p
		ore_seen = ore
		speed = 0.0
		_place()

func act(action: StringName, _slot: int, _arg: Variant) -> void:
	if action == &"dump":
		ore = LOW
		Sfx.play(&"rockfall", skip.global_position, -6.0)
	elif action == &"fill" and (p > 0.97 or p < 0.03):
		_fill()
	elif action == &"fill":
		_due = p < NEAR and speed < 0.0 or p > 1.0 - NEAR and speed > 0.0

func _fill() -> void:
	_due = false
	ore = FULL
	Sfx.play(&"rockfall", skip.global_position, -3.0)

func _on(body: Node3D) -> float:
	var out := 0.0
	for player in Pair.players():
		var at := body.to_local(player.global_position)
		if absf(at.x) < deck.x * 0.5 + 0.2 and absf(at.z) < deck.z * 0.5 + 0.2 and at.y > -0.1 and at.y < 0.6 and Pair.grounded(player):
			out += 1.0
			# And whatever hangs from them.
			if is_instance_valid(CoopLine.current):
				out += CoopLine.current.carried_by(Pair.slot_of(player))
	return out

func weights() -> Vector2:
	var line := CoopLine.current
	var hung := line.load_on(ring.key()) if is_instance_valid(line) else 0.0
	return Vector2(_on(cage) + hung, _on(skip) + ore)

func _under(body: Node3D) -> bool:
	for player in Pair.players():
		var at := body.to_local(player.global_position)
		if absf(at.x) < deck.x * 0.5 + 0.3 and absf(at.z) < deck.z * 0.5 + 0.3 and at.y < -0.3 and at.y > -2.1:
			return true
	return false

func awake() -> bool:
	return not needs_flag or bool(Game.flag(needs_flag))

## Nobody to pull the chain or to weigh the cage down.
func _mind_itself(delta: float) -> float:
	_alone = 0.0 if Coop.together() or not Coop.active or Game.is_busy() else _alone + delta
	if alone_after <= 0.0 or _alone < alone_after:
		return 0.0
	var on := _on(cage) > 0.0
	_stood = _stood + delta if on and p < 0.03 else 0.0
	if _stood > 1.2 and ore < 1.3:
		act(&"fill", 0, null)
	return 0.0 if on or _on(skip) > 0.0 or p < 0.03 and ore >= FULL else 2.0

func run(delta: float) -> void:
	if not awake():
		speed = 0.0
		return
	if p > 0.02 or ore > LOW:
		ore = move_toward(ore, LOW, LEAK * delta)
	var w := weights()
	var net := w.x - w.y + _mind_itself(delta)
	var want := 0.0
	if absf(net) > STILL:
		want = -signf(net) * clampf(0.7 + absf(net) * 1.2, 0.8, 1.7) / rise
	if want < 0.0 and _under(cage) or want > 0.0 and _under(skip):
		want = 0.0
		speed = 0.0
	speed = move_toward(speed, want, 1.1 / rise * delta * 2.0)
	if _due and (speed > 0.0) != (p > 0.5):
		_due = false
	var was := p
	p = clampf(p + speed * delta, 0.0, 1.0)
	if p in [0.0, 1.0]:
		speed = 0.0
		if _due:
			_fill()
		if was != p:
			arrived.emit(p == 1.0)

func follow(delta: float) -> void:
	_shown = p if Coop.host else lerpf(_shown, p, 1.0 - exp(-14.0 * delta))
	_pours = _pours + delta if pouring() else 0.0
	if not pouring() or _pours > ore_falls:
		ore_seen = move_toward(ore_seen, ore, 0.55 * delta)
	_place()

## The hopper is still filling it.
func pouring() -> bool:
	return ore > ore_seen + 0.02

## How high the ore lies, of what it does when full. It stands on the floor and sinks, so nothing of it comes out below.
func level() -> float:
	return remap(ore_seen, LOW, FULL, 0.36, 1.0)

func _place() -> void:
	if Coop.host:
		cage.position = Vector3(0, _shown * rise - deck.y * 0.5, 0)
		skip.position = other + Vector3(0, (1.0 - _shown) * rise - deck.y * 0.5, 0)
	_heap.scale.y = level()
	var top := rise + over
	for i in 2:
		var body := cage if i == 0 else skip
		var length := top - body.position.y
		_chain[i].position = body.position + Vector3.UP * length * 0.5
		_chain[i].scale.y = length
