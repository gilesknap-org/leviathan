class_name Gib extends RigidBody3D
# A short-lived physics scrap: flesh, casings, broken crates. Pooled by Fx.

var wet := false
var sound := &""
var _age := 0.0
var _life := 8.0
var _hits := 0
var _size := 1.0
var _settle_at := 0.0
var mesh := MeshInstance3D.new()
var _carried: Node3D
var _shape := CollisionShape3D.new()

func _init() -> void:
	collision_layer = Layers.DEBRIS
	collision_mask = Layers.WORLD
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	can_sleep = true
	_shape.shape = SphereShape3D.new()
	add_child(_shape)
	add_child(mesh)
	body_entered.connect(_on_touch)

## Something with a form of its own, thrown instead of a plain mesh. Freed when its time is over.
func carry(thing: Node3D) -> void:
	_carried = thing
	mesh.add_child(thing)

func _drop_carried() -> void:
	if _carried:
		_carried.queue_free()
		_carried = null

func throw(from: Transform3D, velocity: Vector3, mesh_: Mesh, material: Material, radius: float, life: float, size := 1.0) -> void:
	_drop_carried()
	mesh.mesh = mesh_
	mesh.material_override = material
	(_shape.shape as SphereShape3D).radius = radius
	global_transform = from
	reset_physics_interpolation()
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
	_size = size
	mesh.top_level = false
	_settle_at = 0.0
	mesh.transform = Transform3D.IDENTITY.scaled(Vector3.ONE * size)
	freeze = false
	sleeping = false
	show()
	process_mode = Node.PROCESS_MODE_INHERIT
	_age = 0.0
	_life = life * randf_range(0.8, 1.2)
	_hits = 0

func retire() -> void:
	hide()
	_drop_carried()
	mesh.top_level = false
	freeze = true
	process_mode = Node.PROCESS_MODE_DISABLED

func _physics_process(delta: float) -> void:
	_age += delta
	if _settle_at > 0.0 and _age >= _settle_at:
		_lie_flat()
	if _age > _life:
		mesh.scale = Vector3.ONE * _size * maxf(0.01, 1.0 - (_age - _life) * 2.0)
		if _age > _life + 0.5:
			retire()

func _on_touch(_body: Node) -> void:
	_hits += 1
	if sound == &"casing" and not mesh.top_level:
		_settle_at = _age + 0.11
	if _hits > 2:
		return
	if sound and linear_velocity.length() > 1.0:
		Sfx.play(sound, global_position, -8.0)
	if wet and _hits == 1:
		Fx.decal(&"blood", global_position, Vector3.UP, randf_range(0.25, 0.6))

# Leave the same sphere in charge of the flight, bounces and sounds.
# The sphere can roll for its entire lifetime. A case catches on its
# lip instead. Stop only its picture once it has found a resting place.
func _lie_flat() -> void:
	_settle_at = 0.0
	if not visible or _age >= _life:
		return
	var at := global_position
	var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 0.05, Layers.WORLD)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.56:
		return
	var up: Vector3 = floor_hit.normal
	var along := global_basis.y.slide(up)
	if along.length_squared() < 0.001:
		along = global_basis.x.slide(up)
	var radius := mesh.mesh.get_aabb().size.x * 0.5
	mesh.top_level = true
	mesh.global_transform = Transform3D(Basis.looking_at(-up, along.normalized()), floor_hit.position + up * radius)
	mesh.reset_physics_interpolation()
