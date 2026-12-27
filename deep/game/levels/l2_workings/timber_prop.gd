class_name TimberProp extends Breakable
# A pit prop. Acid eats its foot, a blast knocks it out; either way the roof above it comes down, hurts what is
# under it and leaves a heap to hide behind.

const EATEN := 14.0
const REACH := 1.9
const CRUSH := 90.0

@export var height := 2.6

var _look := 0.0

func _init() -> void:
	health = 55.0
	only = "acid,blast"
	surface = "wood"

func _ready() -> void:
	size = Vector3(0.34, height, 0.34)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = height * 0.5
	add_child(shape)
	var post := MeshInstance3D.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.15
	trunk.bottom_radius = 0.17
	trunk.height = height - 0.01
	trunk.radial_segments = 10
	trunk.material = WorldMaterials.find("wood")
	post.mesh = trunk
	post.position.y = height * 0.5
	add_child(post)
	for y: float in [0.05, height - 0.06]:
		Build.part(self, Build.block(Vector3(0.7, 0.12, 0.5), 0.02), WorldMaterials.find("wood_dark"), Vector3(0, y, 0))
	Build.part(self, Build.block(Vector3(0.42, 0.34, 0.42), 0.03), Build.paint("b98a1c", 0.0, 0.8), Vector3(0, 0.2, 0))
	super()
	broken.connect(_fall)

func _physics_process(delta: float) -> void:
	_look -= delta
	if _look > 0.0 or health <= 0.0:
		return
	_look = 0.25
	for node: Node in get_tree().get_nodes_in_group(&"hazard"):
		var pool := node as AcidPool
		if pool and pool.global_position.distance_to(global_position) < pool.radius + 0.5:
			var at := global_position + Vector3.UP * 0.3
			take_hit(Hit.make(EATEN * 0.25 * 3.0, &"acid", pool, at, Vector3.UP, 0.0))
			Fx.burst(&"acid_haze", at, Vector3.UP)
			return

func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	_heap_up()
	queue_free()

func _heap_up() -> void:
	var heap := StaticBody3D.new()
	heap.collision_layer = Layers.WORLD
	heap.collision_mask = 0
	heap.set_meta(&"surface", &"stone")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	for i in 5:
		var m := MeshInstance3D.new()
		m.mesh = load("res://world/kit/%s.res" % (["rock_c", "rock_a", "rubble"][i % 3]))
		m.position = Vector3(rng.randf_range(-0.9, 0.9), 0.1 + 0.16 * (i % 2), rng.randf_range(-0.7, 0.7))
		m.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		m.scale = Vector3.ONE * rng.randf_range(0.7, 1.05)
		heap.add_child(m)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 0.8, 1.4)
	shape.shape = box
	shape.position.y = 0.4
	heap.add_child(shape)
	get_parent().add_child.call_deferred(heap)
	heap.position = position

func _fall() -> void:
	var at := global_position
	Sfx.play(&"rockfall", at, 5.0)
	Fx.shake(0.6, at, 14.0)
	Fx.burst(&"dust", at + Vector3.UP * height, Vector3.DOWN)
	for node: Node3D in get_tree().get_nodes_in_group(&"combatant"):
		if node.global_position.distance_to(at) < REACH and node.has_method(&"take_hit"):
			var hit := Hit.make(CRUSH if node is Enemy else 24.0, &"blast", null, node.global_position + Vector3.UP * 1.5, Vector3.DOWN, 4.0)
			hit.stagger = 200.0
			node.call(&"take_hit", hit)
	_heap_up()
