class_name ShockRing extends Node3D
# A wave along the floor from a heavy blow. Jump it, or be somewhere higher.

var speed := 10.0
var reach := 10.0
var damage := 16.0
var owner_body: Enemy

var _radius := 0.8
var _hit := {}
var _ring := MeshInstance3D.new()
var _mesh := TorusMesh.new()
var _puff := 0.0

static func strike(who: Enemy, at: Vector3, damage_: float, reach_ := 10.0, speed_ := 10.0) -> void:
	var ring := ShockRing.new()
	ring.owner_body = who
	ring.damage = damage_
	ring.reach = reach_
	ring.speed = speed_
	who.get_parent().add_child(ring)
	ring.global_position = at

func _ready() -> void:
	add_to_group(&"shock_ring")
	_mesh.rings = 48
	_mesh.ring_segments = 6
	_ring.mesh = _mesh
	_ring.scale.y = 0.35
	_ring.material_override = Fx._glow(Color("ff9a4a"), 1.2)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_shape()

func _shape() -> void:
	_mesh.outer_radius = _radius + 0.16
	_mesh.inner_radius = maxf(_radius - 0.16, 0.01)
	_ring.transparency = clampf(_radius / reach, 0.0, 0.95)

func _physics_process(delta: float) -> void:
	_radius += speed * delta
	_shape()
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.07
		var a := randf() * TAU
		Fx.burst(&"dust", global_position + Vector3(cos(a), 0.1, sin(a)) * _radius, Vector3.UP, 0.8)
	if _radius > reach or not is_instance_valid(owner_body):
		queue_free()
		return
	for body: Node3D in get_tree().get_nodes_in_group(&"combatant"):
		if _hit.has(body) or body == owner_body or not body.targetable() or not owner_body.hostile_to(body):
			continue
		var to := body.global_position - global_position
		if absf(Vector2(to.x, to.z).length() - _radius) > 0.45 or to.y > 0.42 or to.y < -0.8:
			continue
		_hit[body] = true
		var scale_ := Tuning.value(&"enemy_damage") if body is Player else 1.0
		body.take_hit(Hit.make(damage * scale_, &"melee", owner_body, body.global_position, (to * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.5, 7.0))
