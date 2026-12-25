class_name WaterVolume extends Area3D
# Water to wade in. The node sits at the surface; `size` hangs below it. Slows walking, makes
# steps loud and conducts the arc lance. Moving the node moves the water (tides).

signal player_entered(player: Player)
signal player_left(player: Player)

@export var size := Vector3(8, 1.2, 8)

func _init() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.BODIES

func _ready() -> void:
	add_to_group(&"water")
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position.y = -size.y * 0.5
		add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_leave)

func surface_y() -> float:
	return global_position.y

func _on_enter(body: Node3D) -> void:
	var speed: float = absf((body as CharacterBody3D).velocity.y) if body is CharacterBody3D else 0.0
	if speed > 2.0:
		var at := Vector3(body.global_position.x, surface_y(), body.global_position.z)
		Fx.burst(&"splash", at, Vector3.UP, 1.8)
		Sfx.play(&"splash", at)
	if body is Player:
		body.motor.water = self
		player_entered.emit(body)
	elif body is Enemy:
		body.wet += 1

func _on_leave(body: Node3D) -> void:
	if body is Player:
		if body.motor.water == self:
			body.motor.water = null
			# The group also holds the water that is only seen.
			for other: Node in get_tree().get_nodes_in_group(&"water"):
				if other != self and other is WaterVolume and other.overlaps_body(body):
					body.motor.water = other
		player_left.emit(body)
	elif body is Enemy:
		body.wet -= 1
