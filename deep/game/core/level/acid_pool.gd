class_name AcidPool extends Area3D
# Burning ground. Hurts anything but parasites standing in it, then dries.

const DAMAGE := 13.0
## Held here, or it goes with the last pool and the next one has it prepared again: 60 ms.
const SHADER := preload("res://core/shaders/acid_pool.gdshader")

var radius := 1.6
var life := 7.0
var _age := 0.0
var _tick := 0.0
var _shape := SphereShape3D.new()
var _disc: MeshInstance3D
var _light := OmniLight3D.new()

static func spill(parent: Node, at: Vector3, radius_: float, life_: float) -> AcidPool:
	var space := (parent as Node3D).get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 6.0, Layers.WORLD)
	var hit := space.intersect_ray(ray)
	if not hit:
		return null
	var pool := AcidPool.new()
	pool.radius = radius_
	pool.life = life_
	parent.add_child(pool)
	pool.global_position = hit.position
	pool.reset_physics_interpolation()
	Fx.decal(&"acid", hit.position, hit.normal, radius_ * 2.3)
	Sfx.play(&"acid_sizzle", hit.position)
	return pool

func _init() -> void:
	collision_layer = 0
	collision_mask = Layers.BODIES
	add_to_group(&"hazard")

func _ready() -> void:
	var shape := CollisionShape3D.new()
	_shape.radius = radius
	shape.shape = _shape
	add_child(shape)
	_light.light_color = Color("b8ff40")
	_light.omni_range = radius * 2.6
	_light.position.y = 0.5
	add_child(_light)
	if DisplayServer.get_name() != "headless":
		_disc = MeshInstance3D.new()
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE * radius * 2.4
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		quad.material = mat
		_disc.mesh = quad
		_disc.position.y = 0.03
		_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_disc)

func _physics_process(delta: float) -> void:
	_age += delta
	var strength := minf(_age * 4.0, 1.0) * clampf((life - _age) / 1.5, 0.0, 1.0)
	_light.light_energy = strength * (1.1 + sin(_age * 7.0) * 0.12)
	if _disc:
		(_disc.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"strength", strength)
	if _age > life:
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0 or strength < 0.5:
		return
	_tick = 0.2
	for body in get_overlapping_bodies():
		if not body.has_method("take_hit") or absf(body.global_position.y - global_position.y) > 0.9:
			continue
		var scale_ := Tuning.value(&"enemy_damage") if body is Player else 1.0
		body.take_hit(Hit.make(DAMAGE * 0.2 * scale_, &"acid", null, body.global_position, Vector3.UP))
