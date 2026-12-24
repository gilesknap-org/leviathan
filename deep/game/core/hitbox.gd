class_name Hitbox extends Area3D
# A hurtable region that forwards hits to its owner with a damage multiplier.

@export var multiplier := 1.0
@export var part := &"body"
@export var owner_body: Node

func _init() -> void:
	collision_layer = Layers.HITBOX
	collision_mask = 0
	monitoring = false

func _ready() -> void:
	if not owner_body:
		owner_body = _find_owner()

func _find_owner() -> Node:
	var node := get_parent()
	while node:
		if node.has_method("take_hit"):
			return node
		node = node.get_parent()
	return null

func take_hit(hit: Hit) -> void:
	if is_instance_valid(owner_body):
		owner_body.take_hit(hit.scaled(multiplier, part))
