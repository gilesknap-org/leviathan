class_name ShaftLadder extends CoopPiece
# The way back up the shaft for two (pair_shaft.gd): a works ladder in three lengths, folded under the lip of the overlook, and a flap on
# the near edge of the cradle that it stands on. They come out when everybody is below and the cradle is up, not before: until then the one
# above has to step into nothing. After that they stay.

const X := 1.2
const WIDE := 1.3
const SECONDS := 2.4
## The rungs hang this far out from the lip.
const OFF := 0.06
## Everything there is below the overlook, and nothing of the tunnel or the pump hall, which lie as deep.
const BELOW := AABB(Vector3(-60, -60, -130), Vector3(76, 56.5, 70))
## Of the ladder's fourteen rungs, how many are in each length, from below, and how far that one slides.
const LENGTHS := [[0, 5, 1.6], [5, 5, 0.0], [10, 4, -1.6]]

var room: PairShaft
var down := false
var t := 0.0
var ladder: Ladder

var _shown := 0.0
var _flap: Node3D
var _slides: Array[Node3D] = []
var _solid: CollisionShape3D
var _lamp: OmniLight3D
var _sound: Node

func _ready() -> void:
	super()
	position = Vector3(X, PairShaft.LO.y, PairShaft.LIP - OFF - 0.08)
	rotation.y = PI
	var steel := Build.paint("6a6f72", 0.85, 0.45)
	for i in LENGTHS.size():
		var part := Build.joint(self, "Length%d" % (i + 1), Vector3.ZERO)
		var first: int = LENGTHS[i][0]
		var many: int = LENGTHS[i][1]
		var foot := 0.0 if i == 0 else Ladder.FIRST + (first - 0.7) * Ladder.GAP
		var head := foot + 1.9 if i < 2 else 5.0
		for side: float in [-1.0, 1.0]:
			Build.part(part, Build.tube(0.02, 0.02, head - foot, 8), steel, Vector3(side * (0.235 + 0.042 * i), (foot + head) * 0.5, -0.08))
		for k in many:
			Build.part(part, Build.tube(0.016, 0.016, 0.47 + 0.084 * i, 8), steel, Vector3(0, Ladder.FIRST + (first + k) * Ladder.GAP, -0.08), Vector3(0, 0, 90))
		_slides.append(part)
	# The middle length does not move: it hangs from the lip on two straps
	for side: float in [-1.0, 1.0]:
		Build.part(self, Build.block(Vector3(0.03, 1.2, 0.05), 0.005), Build.paint("b98a25", 0.3, 0.7), Vector3(side * 0.36, 3.35, -0.08))
		Build.part(self, Build.block(Vector3(0.036, 0.06, 0.36), 0.005), Build.paint("b98a25", 0.3, 0.7), Vector3(side * 0.36, 3.9, -0.24))
		Build.part(self, Build.block(Vector3(0.1, 0.05, 0.05), 0.005), Build.paint("b98a25", 0.3, 0.7), Vector3(side * 0.32, 2.85, -0.08))
	_lamp = CoopKit.lamp(self, Vector3(0, 2.6, 1.3), "ffd9a0", 5.0, 1.4)
	_make_flap()
	_show()

## It hangs from the cradle and goes up with it, and is something to stand on only when it is level.
func _make_flap() -> void:
	var long := position.z + 0.12 - PairShaft.HI.z
	var body := room.cradle.body
	var edge := Vector3(X, PairShaft.HI.y - 0.03, PairShaft.HI.z) - (PairShaft.LO + PairShaft.HI) * 0.5 + Vector3.UP * 0.15
	_flap = Build.joint(body, "Flap", edge)
	Build.part(_flap, Build.block(Vector3(WIDE, 0.05, long), 0.01), load("res://world/materials/grate.tres"), Vector3(0, 0.005, long * 0.5 + 0.01))
	for side: float in [-0.5, 0.5]:
		Build.part(_flap, Build.block(Vector3(0.06, 0.14, long), 0.01), Build.paint("b98a25", 0.3, 0.7), Vector3(side * (WIDE + 0.06), -0.04, long * 0.5 + 0.01))
	var fixed := StaticBody3D.new()
	fixed.collision_layer = Layers.WORLD
	fixed.collision_mask = 0
	fixed.set_meta(&"surface", &"metal")
	_solid = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE + 0.12, 0.2, long + 0.04)
	_solid.shape = box
	_solid.disabled = true
	fixed.add_child(_solid)
	fixed.position = Vector3(0, -0.1, long * 0.5 - 0.12)
	add_child(fixed)

func state() -> Variant:
	return [down, snappedf(t, 0.01)]

func save_state() -> Variant:
	return true if down else null

func take(value: Variant, now: bool) -> void:
	down = value if value is bool else value[0]
	t = 1.0 if value is bool or now and down else value[1]
	if now:
		_shown = t
		_show()

func run(delta: float) -> void:
	if not down and room.cradle.is_open():
		var all := Pair.players()
		down = not all.is_empty() and all.all(func(p: Player) -> bool: return Pair.is_up(p) and Pair.grounded(p) and BELOW.has_point(p.global_position))
	if down:
		t = move_toward(t, 1.0, delta / SECONDS)

func follow(delta: float) -> void:
	if _shown == t:
		return
	_shown = move_toward(_shown, t, delta * 1.6 / SECONDS)
	if not is_instance_valid(_sound):
		_sound = Sfx.loop(&"lift_loop", self)
	if _shown >= 1.0:
		_sound.queue_free()
		Sfx.play(&"lift_stop", global_position, -6.0)
	_show()

func _show() -> void:
	var out := smoothstep(0.0, 1.0, _shown)
	for i in _slides.size():
		_slides[i].position.y = (1.0 - out) * float(LENGTHS[i][2])
	_flap.rotation.x = (1.0 - out) * PI * 0.5
	_lamp.visible = _shown >= 1.0
	_solid.set_deferred(&"disabled", _shown < 1.0)
	if _shown >= 1.0 and not ladder:
		ladder = Ladder.new()
		ladder.name = "Ladder"
		ladder.rungs = false
		ladder.size = Vector3(0.8, 4.5, 0.9)
		add_child(ladder)
