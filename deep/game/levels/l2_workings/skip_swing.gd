class_name SkipSwing extends Node3D
# An ore skip held back on its chain. Let go, it sweeps the lift floor and hits whatever stands in the way; then the winch draws it back.

const HELD := 1.12
const LENGTH := 8.0
const DAMAGE := 260.0

## Name of the skip's mesh in the built scenery; it is adopted on load.
@export var load_mesh := ""
## Which way it is held back: 1 east, -1 west.
@export var side := 1.0
@export var rewind := 22.0

var angle := HELD
var loose := false
var _speed := 0.0
var _time := 0.0
var _struck := {}
var _area := Area3D.new()

func _ready() -> void:
	add_to_group(&"coop_moving")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var mesh := owner.find_child(load_mesh, true, false) as Node3D
	if mesh:
		mesh.reparent(self, true)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	add_child(body)
	_shape(body, Vector3(2.7, 1.8, 2.3))
	_area.collision_layer = 0
	_area.collision_mask = Layers.BODIES
	add_child(_area)
	_shape(_area, Vector3(3.3, 2.4, 2.9))
	rotation.z = angle * side
	RestPaint.hold(self)

func _shape(owner_: CollisionObject3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = -LENGTH
	owner_.add_child(shape)

func ready_to_swing() -> bool:
	return not loose and angle >= HELD - 0.01

func release() -> void:
	if not ready_to_swing():
		return
	loose = true
	_time = 0.0
	_struck.clear()
	Sfx.play(&"metal_groan", global_position, 4.0)

func _physics_process(delta: float) -> void:
	if not loose:
		if angle < HELD:
			angle = minf(angle + delta * HELD / rewind, HELD)
			rotation.z = angle * side
		return
	_time += delta
	_speed += (-9.8 / LENGTH * 2.0 * sin(angle) - _speed * 0.28) * delta
	angle += _speed * delta
	rotation.z = angle * side
	var pace := absf(_speed) * LENGTH
	if pace > 4.0:
		for body in _area.get_overlapping_bodies():
			if _struck.has(body) or not body.has_method("take_hit"):
				continue
			_struck[body] = true
			var way := global_basis.x * signf(_speed) * side
			var hit := Hit.make(DAMAGE if body is Enemy else 45.0, &"blast", null, body.global_position + Vector3.UP * 1.4, way, 18.0)
			hit.stagger = 400.0
			body.take_hit(hit)
			Fx.shake(0.7, body.global_position, 18.0)
			Sfx.play(&"spanner_hit_metal", body.global_position, 6.0)
	if _time > 9.0 and absf(angle) < 0.12:
		loose = false
		_speed = 0.0
