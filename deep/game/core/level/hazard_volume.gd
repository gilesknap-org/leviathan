class_name HazardVolume extends Area3D
# Machinery, drills, steam, void: hurts everything inside. Works on enemies as well as the player,
# so it can be used as a weapon. Give it a CollisionShape3D or set `size`.

@export var size := Vector3(2, 2, 2)
## Damage per second, applied in five ticks.
@export var damage := 60.0
@export var kind := &"melee"
@export var active := true
## Follow a flag instead: on while it is set.
@export var follows_flag := &""
@export var hurts_player := true

var _tick := 0.0

func _init() -> void:
	collision_layer = 0
	collision_mask = Layers.BODIES
	add_to_group(&"hazard")

func _ready() -> void:
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		add_child(shape)

func is_live() -> bool:
	return bool(Game.flag(follows_flag)) if follows_flag else active

func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not is_live():
		return
	_tick = 0.2
	for body in get_overlapping_bodies():
		if not body.has_method("take_hit") or (body is Player and not hurts_player):
			continue
		var out := ((body.global_position - global_position) * Vector3(1, 0, 1)).normalized()
		var hit := Hit.make(damage * 0.2, kind, null, body.global_position + Vector3.UP, out, 3.0)
		hit.stagger = damage * 0.2
		body.take_hit(hit)
