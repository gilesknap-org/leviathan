class_name Gib extends RigidBody3D
# A short-lived physics scrap: flesh, casings, broken crates. Pooled by Fx.

var wet := false
var sound := &""
var _age := 0.0
var _life := 8.0
var _hits := 0
var _size := 1.0
var mesh := MeshInstance3D.new()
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

func throw(from: Transform3D, velocity: Vector3, mesh_: Mesh, material: Material, radius: float, life: float, size := 1.0) -> void:
	mesh.mesh = mesh_
	mesh.material_override = material
	(_shape.shape as SphereShape3D).radius = radius
	global_transform = from
	reset_physics_interpolation()
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))
	_size = size
	mesh.scale = Vector3.ONE * size
	freeze = false
	sleeping = false
	show()
	process_mode = Node.PROCESS_MODE_INHERIT
	_age = 0.0
	_life = life * randf_range(0.8, 1.2)
	_hits = 0

func retire() -> void:
	hide()
	freeze = true
	process_mode = Node.PROCESS_MODE_DISABLED

func _physics_process(delta: float) -> void:
	_age += delta
	if _age > _life:
		mesh.scale = Vector3.ONE * _size * maxf(0.01, 1.0 - (_age - _life) * 2.0)
		if _age > _life + 0.5:
			retire()

func _on_touch(_body: Node) -> void:
	_hits += 1
	if _hits > 2:
		return
	if sound and linear_velocity.length() > 1.0:
		Sfx.play(sound, global_position, -8.0)
	if wet and _hits == 1:
		Fx.decal(&"blood", global_position, Vector3.UP, randf_range(0.25, 0.6))
