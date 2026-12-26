class_name HeightsSwans extends Node3D
# Swan boats on a chain round the lake and through the tunnel. Step on, sit back, say nothing.

@export var count := 7
@export var speed := 1.15
@export var path: Array = []
@export var level := -0.57

var running := true
var _curve := Curve3D.new()
var _boats: Array[AnimatableBody3D] = []
var _long := 1.0
var _at := 0.0
var _clock := 0.0
var _creak := 2.0

func _ready() -> void:
	add_to_group(&"heights_swans")
	var pts: Array[Vector3] = []
	for p: Array in path:
		pts.append(Vector3(p[0], level, p[1]))
	for i in pts.size() + 1:
		var a := pts[(i - 1 + pts.size()) % pts.size()]
		var b := pts[i % pts.size()]
		var c := pts[(i + 1) % pts.size()]
		var along := (c - a) * 0.17
		_curve.add_point(b, -along, along)
	_long = _curve.get_baked_length()
	for i in count:
		var boat := HeightsParts.body(&"wood")
		boat.name = "Swan%d" % i
		boat.add_child(HeightsParts.part(self, "swan"))
		HeightsParts.block(boat, Vector3(1.5, 0.2, 2.7), Vector3(0, -0.1, 0.1))
		for x: float in [-0.8, 0.8]:
			HeightsParts.block(boat, Vector3(0.16, 0.6, 2.2), Vector3(x, 0.1, 0.2))
		HeightsParts.block(boat, Vector3(1.3, 0.95, 0.2), Vector3(0, 0.45, 0.8))
		HeightsParts.block(boat, Vector3(0.4, 2.4, 0.4), Vector3(0, 1.2, -1.5))
		add_child(boat)
		_boats.append(boat)
	_place()

func _physics_process(delta: float) -> void:
	_clock += delta
	_creak -= delta
	if _creak <= 0.0 and running:
		_creak = randf_range(2.5, 6.0)
		HeightsParts.play(_boats.pick_random(), "swan", Vector3.ZERO, 0.0, 1.0, 25.0)
	if running:
		_at += speed * delta
	# The other machine has them from the host
	if not Coop.guest:
		_place()

func _place() -> void:
	for i in _boats.size():
		var s := fposmod(_at + _long * i / _boats.size(), _long)
		var p := _curve.sample_baked(s, true)
		var q := _curve.sample_baked(fposmod(s + 0.8, _long), true)
		_boats[i].global_position = p + Vector3.UP * sin(_clock * 1.1 + i * 2.0) * 0.03
		if q.distance_to(p) > 0.05:
			_boats[i].global_rotation = Vector3(0, atan2(-(q.x - p.x), -(q.z - p.z)), sin(_clock * 0.9 + i) * 0.02)

func nearest(at: Vector3) -> Node3D:
	var best: Node3D = _boats[0]
	for b in _boats:
		if b.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = b
	return best
