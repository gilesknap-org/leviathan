class_name Spit extends Node3D
# A lobbed glob: acid that leaves a pool, or slag that bursts. Can be shot out of the air.

const GRAVITY := 12.0

## Made once: a round mesh takes some milliseconds, and up to five are thrown at a time.
static var _drop: Mesh
static var _tail: Mesh

var velocity := Vector3.ZERO
## Where it is meant to come down.
var mark := Vector3.ZERO
var thrower: Enemy
var damage := 14.0
var kind := &"acid"
var pool_radius := 1.5
var pool_life := 6.5

var _age := 0.0
var _box := Hitbox.new()
var _popped := false

static func lob(from: Vector3, to: Vector3, who: Enemy, speed := 13.0, kind_ := &"acid") -> Spit:
	var s := Spit.new()
	s.thrower = who
	s.mark = to
	s.kind = kind_
	var time := clampf(from.distance_to(to) / speed, 0.45, 1.5)
	s.velocity = (to - from) / time + Vector3.UP * GRAVITY * time * 0.5
	who.get_parent().add_child(s)
	s.global_position = from
	s.reset_physics_interpolation()
	return s

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_to_group(&"projectile")
	var acid := kind == &"acid"
	var color := "c8f53c" if acid else "ff7a2a"
	if not _drop:
		_drop = Build.ball(Vector3(0.26, 0.26, 0.36))
		_tail = Build.ball(Vector3.ONE * 0.14)
	Build.part(self, _drop, Build.paint(color, 0.0, 0.2, 2.2))
	Build.part(self, _tail, Build.paint(color, 0.0, 0.2, 2.2), Vector3(0.05, 0.08, 0.2))
	var light := OmniLight3D.new()
	light.light_color = Color(color)
	light.light_energy = 1.6
	light.omni_range = 4.5
	add_child(light)
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.26
	shape.shape = ball
	_box.add_child(shape)
	_box.owner_body = self
	add_child(_box)
	Sfx.loop(&"spit_fly", self, -6.0)

func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y -= GRAVITY * delta
	var next := global_position + velocity * delta
	var ray := PhysicsRayQueryParameters3D.create(global_position, next + velocity.normalized() * 0.12, Layers.WORLD | Layers.BODIES)
	if is_instance_valid(thrower):
		ray.exclude = [thrower.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		_burst(hit.position, hit.normal)
		return
	global_position = next
	if velocity.length() > 0.1:
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)
	if _age > 5.0:
		queue_free()

## Shot down in flight: a smaller burst where it was.
func take_hit(_hit: Hit) -> void:
	if not _popped:
		Fx.burst(&"acid" if kind == &"acid" else &"sparks_big", global_position, Vector3.UP, 0.8)
		Sfx.play(&"acid_burst", global_position, -4.0)
		_popped = true
		queue_free()

func _burst(at: Vector3, normal: Vector3) -> void:
	_popped = true
	if kind != &"acid":
		Fx.explosion(at + normal * 0.2, 2.6, damage, thrower if is_instance_valid(thrower) else null)
		queue_free()
		return
	Fx.burst(&"acid", at, normal, 1.0)
	Fx.burst(&"acid_haze", at, Vector3.UP, 0.7)
	Sfx.play(&"acid_burst", at)
	for body: Node3D in get_tree().get_nodes_in_group(&"combatant"):
		if body == thrower or not body.targetable() or body.aim_point().distance_to(at) > 1.7 + body.aim_radius():
			continue
		if is_instance_valid(thrower) and not thrower.hostile_to(body):
			continue
		var scale_ := Tuning.value(&"enemy_damage") if body is Player else 1.0
		var source: Node = thrower if is_instance_valid(thrower) else null
		body.take_hit(Hit.make(damage * scale_, &"acid", source, body.aim_point(), velocity.normalized(), 3.0))
	AcidPool.spill(get_parent(), at + normal * 0.3, pool_radius, pool_life)
	queue_free()
