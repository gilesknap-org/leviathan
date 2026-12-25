class_name Ear extends CoopPiece
# A listening frill. Struck with a fork it holds the note for four seconds, and whatever asks it can feel how much is left.
#   "high"   tall narrow fronds: answers the high fork      "low"   broad flat lips: answers the low one
#   "deep"   both together: answers a chord, which counts as either note, for twice as long
# A frill that does not want your note shivers and tells you so.

signal sung(note: String, slot: int)

const HOLDS := 4.0
const CHORD_WINDOW := 0.5

@export_enum("high", "low", "deep", "any") var wants := "any"
@export var holds := HOLDS
## False while it is folded shut and cannot hear.
var awake := true

## Seconds left of each note.
var left := {high = 0.0, low = 0.0}
## When each was last struck, by the clock both machines share.
var _struck := {high = -99.0, low = -9.0}
var _by := 0
var _note := "high"
var _fronds: Array[Node3D] = []
var _skin: StandardMaterial3D
var _count := 0
var _open := 1.0

func _ready() -> void:
	super()
	add_to_group(&"ear")
	_build()

## 0 to 1: how firmly the tissue holds this note. Falls through the last second, in plain sight.
func note(kind: String) -> float:
	return clampf(left[kind], 0.0, 1.0)

func hears(kind: String) -> bool:
	return awake and (wants in ["any", "deep"] or wants == kind)

func state() -> Variant:
	return [snappedf(left.high, 0.05), snappedf(left.low, 0.05), awake, _count, _by, _note]

func save_state() -> Variant:
	return null

func take(value: Variant, _now: bool) -> void:
	left.high = value[0]
	left.low = value[1]
	awake = value[2]
	if value[3] != _count:
		_count = value[3]
		_by = value[4]
		_note = value[5]
		_shiver()

func act(action: StringName, slot: int, arg: Variant) -> void:
	if action != &"strike" or not arg is Array or arg.size() != 2 or not arg[1] is float or not is_finite(arg[1]) or not left.has(arg[0]):
		return
	var kind: String = arg[0]
	_count += 1
	_by = slot
	_note = kind
	if hears(kind):
		_struck[kind] = clampf(float(arg[1]), Coop.clock() - 0.5, Coop.clock() + 0.1)
		if wants != "deep":
			left[kind] = holds
			sung.emit(kind, slot)
		elif absf(_struck.high - _struck.low) <= CHORD_WINDOW:
			left.high = holds * 2.0
			left.low = holds * 2.0
			sung.emit("chord", slot)
	_shiver()

func run(delta: float) -> void:
	for kind: String in left:
		left[kind] = maxf(left[kind] - delta, 0.0)

func _shiver() -> void:
	var who := Pair.by_slot(_by)
	if who and not Pair.is_local(who):
		ForkTool.ring(_note, who.global_position + Vector3.UP * 1.3)
	Fx.flash(global_position + global_basis.z * 0.3, Color("7fe8d2"), 2.0, 5.0, 0.4)

func _build() -> void:
	_skin = Build.paint("c06a72", 0.0, 0.45, 0.5).duplicate()
	Build.part(self, Build.ball(Vector3(0.7, 0.7, 0.3)), Build.paint("5b2f3a", 0.0, 0.6))
	# What it grows from the wall by.
	Build.part(self, Build.tube(0.13, 0.19, 0.38), Build.paint("5b2f3a", 0.0, 0.6), Vector3(0, 0, -0.305), Vector3(90, 0, 0))
	var tall := wants in ["high", "any", "deep"]
	var broad := wants in ["low", "any", "deep"]
	if tall:
		for i in 7:
			var a := lerpf(-1.1, 1.1, i / 6.0)
			var f := Build.joint(self, "Tall%d" % i, Vector3(sin(a) * 0.2, 0.12 + cos(a) * 0.12, 0.1), Vector3(0, 0, -rad_to_deg(a)))
			Build.part(f, Build.tube(0.008, 0.035, 0.75, 6), _skin, Vector3(0, 0.37, 0))
			_fronds.append(f)
	if broad:
		for i in 3:
			var f := Build.joint(self, "Broad%d" % i, Vector3((i - 1) * 0.28, -0.22, 0.12), Vector3(20, 0, (i - 1) * 28.0))
			Build.part(f, Build.ball(Vector3(0.42, 0.24, 0.1)), _skin, Vector3(0, -0.1, 0))
			_fronds.append(f)

func follow(delta: float) -> void:
	var held := maxf(note("high"), note("low"))
	_open = move_toward(_open, 1.0 if awake else 0.25, delta * 2.0)
	_skin.emission_energy_multiplier = (0.35 + 2.6 * held) * _open
	var t := Time.get_ticks_msec() * 0.001
	for i in _fronds.size():
		_fronds[i].scale = Vector3.ONE * _open * (1.0 + 0.12 * held * sin(t * 30.0 + i))
