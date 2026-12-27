class_name PairMast extends CoopPiece
# The fallen mast for two. It takes both, a bar each, too far apart for one: one end alone comes up a hand's breadth, groans and
# lies down again. Together it goes up, and the level does the rest as for one (Topside._on_lift). Whoever is left alone for a
# while lifts it as one player does. The bars are there only with two.

## On both machines, when it is up.
signal lifted

const HEAVE := 1.5
## Along the mast from the level's own lifting place, in metres, and how far out from its middle.
const ENDS := [-2.7, 2.5]
const OUT := 0.72
## The mast's own line, as topside.gd has it, from the one who is trapped.
const FROM := Vector3(-10.4, 0.8, 6.1)
const TO := Vector3(5.2, 1.1, -1.9)
const HERE := 0.63

var up := false
var strain := 0.0
## The host's word: one may lift it alone.
var one := false

var _alone := 0.0
## How long somebody here has been lifting by themselves.
var _waited := 0.0
var _shown := 0.0
var _tried := false
var _bars := Node3D.new()
var _ends: Array[Handle] = []
var _parts: Array[Node3D] = []

func _ready() -> void:
	super()
	_bars.name = "Bars"
	add_child(_bars)
	var trapped: Vector3 = (owner.find_child("Trapped") as Node3D).global_position
	var along := (TO - FROM).normalized()
	var side := Vector3(-along.z, 0, along.x).normalized()
	for i in 2:
		var at: Vector3 = trapped + FROM.lerp(TO, HERE) + along * float(ENDS[i])
		var bar := Node3D.new()
		bar.name = "Bar%d" % i
		_bars.add_child(bar)
		bar.global_position = at
		var m := Mold.new()
		m.tube("steel_dark", [-side * 0.55 - Vector3.UP * 0.05, side * (OUT + 0.12) + Vector3.UP * 0.06], 0.026, 10)
		m.tube("~canvas", [side * (OUT - 0.16) + Vector3.UP * 0.045, side * (OUT + 0.12) + Vector3.UP * 0.06], 0.036, 10)
		for s: float in [-0.07, 0.07]:
			m.hoop("rope", 0.36, 0.014, Mold.along(along * s, along), 20, 6)
		m.build(bar, "Mesh")
		var h := Handle.new()
		h.name = "End%d" % i
		h.verb = "to lift this end"
		h.extra_reach = 0.6
		h.enabled = false
		bar.add_child(h)
		h.position = side * OUT + Vector3.UP * 0.05
		_ends.append(h)

func state() -> Variant:
	return [up, snappedf(strain, 0.02), one]

## Once it is up the level's own flag remembers it.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func take(value: Variant, now: bool) -> void:
	strain = value[1]
	one = value[2]
	if value[0] and not up:
		up = true
		if not now:
			lifted.emit()

func _wanted() -> bool:
	return Game.flag(&"topside_saddle") and not Game.flag(&"topside_biscuit") and not up

func run(delta: float) -> void:
	_alone = 0.0 if Coop.together() or Game.is_busy() else _alone + delta
	one = not Coop.together() and (one or not Coop.paired or _alone >= CoopTale.ALONE)
	if not _wanted() or one:
		strain = 0.0
		return
	# From the middle one person can reach either bar, but not lift both
	var here: Array = _held.get("End0", {}).keys()
	var there: Array = _held.get("End1", {}).keys()
	var both := here.any(func(a: int) -> bool: return there.any(func(b: int) -> bool: return a != b))
	if both:
		strain = minf(strain + delta / HEAVE, 1.0)
	else:
		strain = move_toward(strain, 0.14 if here or there else 0.0, delta * 1.6)
	if strain >= 1.0:
		up = true
		lifted.emit()

func follow(delta: float) -> void:
	var on := _wanted() and not one
	var solo := owner.find_child("Lift") as Interactable
	solo.enabled = _wanted() and one
	_bars.visible = not one and not Game.flag(&"topside_biscuit") and not up
	var mine := _ends.any(func(h: Handle) -> bool: return is_instance_valid(h.holder))
	_waited = _waited + delta if mine and strain < 0.3 else 0.0
	for h in _ends:
		h.enabled = on
		h.waiting = "Lift one end each" if _waited > 0.8 else ""
		if is_instance_valid(h.holder) and on:
			Settings.rumble(0.15 + strain * 0.5, strain * 0.4, 0.1)
	if strain > 0.05 and not _tried:
		Sfx.play(&"metal_groan", _ends[0].global_position, -4.0, 1.25)
	_tried = strain > 0.05
	_shown = lerpf(_shown, strain, 1.0 - exp(-12.0 * delta))
	if up:
		return
	_raise(_shown)

## The whole thing, wires and all, by up to a hand's length.
func _raise(share: float) -> void:
	if _parts.is_empty():
		for m: Node3D in get_tree().get_nodes_in_group(&"fallen_mast"):
			m.set_meta(&"lay", m.position)
			_parts.append(m)
	if absf(share) < 0.001 and is_equal_approx(_bars.position.y, 0.0):
		return
	var by := Vector3.UP * (0.3 * share if share > 0.001 else 0.0)
	for m in _parts:
		m.position = (m.get_meta(&"lay") as Vector3) + by
	_bars.position = by
