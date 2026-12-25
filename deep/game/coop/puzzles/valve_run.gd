class_name ValveRun extends CoopPiece
# A passage of muscle valves along -Z. An opening travels it, one valve after another: always from the near end (this
# node) to the far end. The low note at the near ear sends one; the high note at the far ear calls one.
# The far ear is a shy thing: it only wakes while an opening is on its way, or somebody is in the passage.
# A valve never shuts on anyone, only in front of them.

signal passed(slot: int)

const STEP := 1.2
const OPEN := 1.35
const LEAD := 0.45

@export var valves := 4
@export var gap := 5.5
@export var width := 2.6
@export var height := 2.8
var near_ear: Ear
var far_ear: Ear

## Age of each opening in seconds.
var waves: Array = []
var _wide: Array[float] = []
var _halves: Array = []

func _ready() -> void:
	super()
	for i in valves:
		_wide.append(0.0)
		var pair: Array[AnimatableBody3D] = []
		for side: float in [-1.0, 1.0]:
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
			body.collision_layer = Layers.WORLD
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(width * 0.5, height, 0.5)
			shape.shape = box
			body.add_child(shape)
			Build.part(body, Build.ball(Vector3(width * 0.62, height * 1.08, 0.9)), Build.paint("b05662", 0.0, 0.5, 0.15))
			body.position = Vector3(side * width * 0.25, height * 0.5, z_of(i))
			add_child(body)
			pair.append(body)
		_halves.append(pair)

func z_of(i: int) -> float:
	return -gap * (i + 0.5)

## Set once both ears exist.
func listen(near: Ear, far: Ear) -> void:
	near_ear = near
	far_ear = far
	near.sung.connect(func(note: String, _slot: int) -> void: _launch(note == "low"))
	far.sung.connect(func(note: String, _slot: int) -> void: _launch(note == "high"))

func _launch(right: bool) -> void:
	if right and Coop.host and (waves.is_empty() or waves.min() > 0.5):
		waves.append(0.0)

func state() -> Variant:
	return waves.map(func(t: float) -> float: return snappedf(t, 0.05))

func save_state() -> Variant:
	return null

func take(value: Variant, _now: bool) -> void:
	waves = value

func run(delta: float) -> void:
	for i in waves.size():
		waves[i] += delta
	waves = waves.filter(func(t: float) -> bool: return t < LEAD + STEP * valves + OPEN)
	if far_ear:
		far_ear.awake = not waves.is_empty() or occupied()

func occupied() -> bool:
	for p in Pair.players():
		var at := to_local(p.global_position)
		if at.z < z_of(0) and at.z > z_of(valves - 1) and absf(at.x) < width and absf(at.y - height * 0.5) < height:
			return true
	return false

func is_open(i: int) -> bool:
	for t: float in waves:
		var from := LEAD + STEP * i
		if t > from and t < from + OPEN:
			return true
	return false

func _in_valve(i: int) -> bool:
	for p in Pair.players():
		var at := to_local(p.global_position)
		if absf(at.z - z_of(i)) < 0.75 and absf(at.x) < width * 0.6 and absf(at.y - height * 0.5) < height:
			return true
	return false

func follow(delta: float) -> void:
	for i in valves:
		var was := _wide[i]
		var want := 1.0 if is_open(i) else 0.0
		if want < was and _in_valve(i):
			want = was
		_wide[i] = move_toward(was, want, delta * 6.0)
		if want > was and was == 0.0:
			# Each answers a step higher, so the ear can follow it down the passage.
			Sfx.play(&"host_idle", to_global(Vector3(0, 1.4, z_of(i))), 2.0, 0.8 + 0.2 * i)
		for k in 2:
			var side := -1.0 if k == 0 else 1.0
			if Coop.host:
				_halves[i][k].position.x = side * width * (0.25 + 0.5 * _wide[i])
