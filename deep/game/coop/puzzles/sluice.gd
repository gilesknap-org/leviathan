class_name Sluice extends CoopPiece
# Two locks side by side with a gate between. What leaves one enters the other, and their tides are opposite. A paddle
# held in a lock sends that lock's water away: it lowers you and lifts your partner. Left alone they level out.
# A grating floats on each and carries people up and down.

## Centres of the two locks, at the height of the mean water.
@export var lock_a := Vector3(-3.5, 1, 0)
@export var lock_b := Vector3(3.5, 1, 0)
@export var bore := Vector2(4, 4)
@export var tide := 0.6
@export var period := 18.0
@export var most := 8.6
@export var rate := 1.5
@export var settle := 0.3
## The grating is the lid of a float this deep, so nobody can walk in underneath when it is high.
@export var hull := 9.5

## Metres of water moved from A to B.
var q := 0.0
var clock := 0.0
var rafts: Array[AnimatableBody3D] = []
var _water: Array[MeshInstance3D] = []
var _paddles: Array = [[], []]
var _shown := 0.0
var _flow := 0.0
var _sound: Node

func _ready() -> void:
	super()
	for i in 2:
		var raft := AnimatableBody3D.new()
		raft.name = "Raft%d" % i
		raft.sync_to_physics = false
		raft.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		raft.collision_layer = Layers.WORLD
		raft.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(bore.x - 0.1, hull, bore.y - 0.1)
		shape.shape = box
		shape.position.y = 0.125 - hull * 0.5
		raft.add_child(shape)
		for k in 7:
			Build.part(raft, Build.block(Vector3(bore.x - 0.1, 0.22, 0.28)), Build.paint("5b4630", 0.0, 0.8), Vector3(0, 0, lerpf(-0.5, 0.5, k / 6.0) * (bore.y - 0.5)))
		add_child(raft)
		rafts.append(raft)
		var water := StandardMaterial3D.new()
		water.albedo_color = Color(0.08, 0.2, 0.22, 0.85)
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.roughness = 0.05
		_water.append(Build.part(self, Build.block(Vector3(bore.x, 0.06, bore.y), 0.01), water))
	_place()

## A paddle in lock `which` (0 or 1).
func add_paddle(which: int, id: String, place: Vector3, turn := 0.0) -> Handle:
	var h := Handle.new()
	h.name = "Paddle" + id
	h.verb = "to lower the water here"
	h.position = place
	h.rotation_degrees.y = turn
	Build.part(h, Build.block(Vector3(0.3, 1.25, 0.12)), Build.paint("4a5055", 0.7, 0.5), Vector3(0, -0.475, -0.1))
	for x: float in [-0.12, 0.12]:
		Build.part(h, Build.tube(0.015, 0.015, 0.14), Build.paint("4a5055", 0.7, 0.5), Vector3(x, 0, 0.02), Vector3(90, 0, 0))
	Build.part(h, Build.tube(0.025, 0.025, 0.6), Build.paint("e39a3b", 0.4, 0.5), Vector3(0, 0, 0.08), Vector3(0, 0, 90))
	add_child(h)
	_paddles[which].append(String(h.name))
	return h

func swell() -> float:
	return tide * sin(TAU * clock / period)

func level(which: int) -> float:
	return (lock_a.y + swell() - _shown) if which == 0 else (lock_b.y - swell() + _shown)

func state() -> Variant:
	return [snappedf(q, 0.01), snappedf(clock, 0.02)]

func take(value: Variant, now: bool) -> void:
	q = value[0]
	clock = value[1]
	if now:
		_shown = q

func run(delta: float) -> void:
	clock = fmod(clock + delta, period)
	var push := 0.0
	for id: String in _paddles[0]:
		push += 1.0 if hands(id) else 0.0
	for id: String in _paddles[1]:
		push -= 1.0 if hands(id) else 0.0
	_flow = move_toward(_flow, push * rate, 3.0 * delta)
	if push == 0.0 and absf(_flow) < 0.05:
		q = move_toward(q, 0.0, settle * delta)
	q = clampf(q + _flow * delta, -most, most)

func follow(delta: float) -> void:
	if Coop.guest:
		clock = fmod(clock + delta, period)
	var was := _shown
	_shown = q if Coop.host else lerpf(_shown, q, 1.0 - exp(-8.0 * delta))
	_place()
	var rush := absf(_shown - was) / delta > 0.5
	if rush and not is_instance_valid(_sound):
		_sound = Sfx.loop(&"steam", self, -8.0)
	elif not rush and is_instance_valid(_sound):
		_sound.queue_free()
		_sound = null

func _place() -> void:
	for i in 2:
		var centre := lock_a if i == 0 else lock_b
		if Coop.host:
			rafts[i].position = Vector3(centre.x, level(i) + 0.05, centre.z)
		_water[i].position = Vector3(centre.x, level(i) - 0.02, centre.z)
