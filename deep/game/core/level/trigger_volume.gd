class_name TriggerVolume extends Area3D
# An Area3D that notices the player. Give it a CollisionShape3D child, or just set `size`
# for a box centred on the node.

signal player_entered(player: Player)
signal player_left(player: Player)

@export var size := Vector3(6, 4, 6)

var _inside := 0

func _init() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.PLAYER

func _enter_tree() -> void:
	if find_children("*", "CollisionShape3D", true, false).is_empty() and find_children("*", "CollisionPolygon3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		add_child(shape)
	if not body_entered.is_connected(_on_enter):
		body_entered.connect(_on_enter)
		body_exited.connect(_on_leave)

func has_player() -> bool:
	return _inside > 0

func holds_all() -> bool:
	return _inside >= Coop.players().size()

func _on_enter(body: Node3D) -> void:
	if body is Player:
		_inside += 1
		player_entered.emit(body)
		_entered(body)

func _on_leave(body: Node3D) -> void:
	if body is Player:
		_inside = maxi(_inside - 1, 0)
		player_left.emit(body)
		_left(body)

func _entered(_player: Player) -> void:
	pass

func _left(_player: Player) -> void:
	pass
