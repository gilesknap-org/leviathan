class_name ExplosiveBarrel extends StaticBody3D
# Shoot it, or lead something past it. A short burning fuse gives everyone a chance to run.

signal exploded

@export var radius := 5.0
@export var damage := 110.0
@export var fuse := 0.9
## Acid instead of fire.
@export var acid := false

## Its blast misses nobody within reach. See Fx.explosion.
var sure := true
var _health := 14.0
var _lit := -1.0
var _light: OmniLight3D

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"scenery")
	collision_layer = Layers.WORLD | Layers.FRAGILE
	collision_mask = 0
	set_meta(&"surface", &"metal")
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var tube := CylinderShape3D.new()
		tube.radius = 0.3
		tube.height = 0.9
		shape.shape = tube
		shape.position.y = 0.45
		add_child(shape)
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		var real := PickupModels.find(["barrel_acid" if acid else "barrel_explosive"])
		if real:
			add_child(real)
			return
		var red := Build.paint("7f9a22" if acid else "9a2f1e", 0.4, 0.5)
		Build.part(self, Build.tube(0.29, 0.29, 0.88, 20), red, Vector3(0, 0.44, 0))
		for y: float in [0.03, 0.3, 0.6, 0.86]:
			Build.part(self, Build.tube(0.31, 0.31, 0.04, 20), Build.paint("3b3f42", 0.8, 0.5), Vector3(0, y, 0))
		Build.part(self, Build.tube(0.293, 0.293, 0.12, 20), Build.paint("e3c23b", 0.0, 0.6, 0.15), Vector3(0, 0.45, 0))

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	queue_free()

func take_hit(hit: Hit) -> void:
	if Coop.relay(self, hit):
		return
	_health -= hit.damage
	if _health > 0.0 or _lit >= 0.0:
		return
	# Another blast sets it off almost at once.
	_lit = 0.12 if hit.kind == &"blast" else fuse
	Sfx.play(&"barrel_fuse", global_position)
	_light = OmniLight3D.new()
	_light.light_color = Color("b8ff40") if acid else Color("ff8a30")
	_light.omni_range = 4.0
	_light.position.y = 1.0
	add_child(_light)

func _physics_process(delta: float) -> void:
	if _lit < 0.0:
		return
	_lit -= delta
	_light.light_energy = randf_range(1.5, 4.0)
	Fx.burst(&"acid" if acid else &"sparks", global_position + Vector3.UP * 0.9, Vector3.UP, 0.5)
	if _lit < 0.0:
		collision_layer = 0
		var at := global_position + Vector3.UP * 0.4
		var parent := get_parent()
		Persistent.remember(self, true)
		exploded.emit()
		queue_free()
		Fx.explosion(at, radius, damage, null, &"blast", acid, sure)
		if acid:
			AcidPool.spill(parent, at, 2.2, 9.0)
