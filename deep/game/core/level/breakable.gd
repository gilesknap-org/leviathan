class_name Breakable extends StaticBody3D
# Boards, crates, cracked walls. Breaks into scraps of its own meshes and may hide a pickup.

signal broken

@export var health := 20.0
## Only these kinds of damage count, comma separated. Empty means any. E.g. "blast,pellet".
@export var only := ""
@export_enum("wood", "stone", "metal", "glass", "flesh") var surface := "wood"
@export var size := Vector3(0.8, 0.8, 0.8)
@export var drops := &""
@export var drop_amount := 6

var _shaken := 0.0

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"scenery")
	collision_layer = Layers.WORLD | Layers.FRAGILE
	collision_mask = 0
	set_meta(&"surface", StringName(surface))
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		add_child(shape)
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		_build()

func _build() -> void:
	var wood := Build.paint("6b4a2c", 0.0, 0.85)
	if surface != "wood":
		Build.part(self, Build.block(size, 0.05), Build.paint("5b5650", 0.0, 0.9))
		return
	Build.part(self, Build.block(size * 0.94, 0.01), Build.paint("4b331e", 0.0, 0.9))
	var plank := size.y / 4.0
	for i in 4:
		for z: float in [-0.5, 0.5]:
			Build.part(self, Build.block(Vector3(size.x, plank * 0.9, size.z * 0.05), 0.008), wood, Vector3(0, -size.y * 0.5 + plank * (i + 0.5), size.z * z))

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	queue_free()

func take_hit(hit: Hit) -> void:
	if health <= 0.0 or Coop.relay(self, hit):
		return
	if only and String(hit.kind) not in only.replace(" ", "").split(","):
		return
	health -= hit.damage
	if health <= 0.0:
		smash(hit.direction)

func smash(direction := Vector3.UP) -> void:
	health = 0.0
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var away := (m.global_position - global_position).normalized() * 1.5 + direction * 3.0 + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), randf_range(-1, 1))
		Fx.scrap(m.mesh, m.get_active_material(0), m.global_transform, away, minf(size.length() * 0.08, 0.12), 6.0)
	var at := global_position
	Fx.burst(&"splinters" if surface == "wood" else &"chips", at, direction, 2.0)
	Fx.burst(&"dust", at, Vector3.UP, 2.2)
	Sfx.play(StringName("break_" + surface), at)
	Game.make_noise(at, 14.0, null)
	if drops:
		Pickup.drop(get_parent(), at, drops, drop_amount)
	Persistent.remember(self, true)
	broken.emit()
	queue_free()
