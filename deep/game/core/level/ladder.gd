class_name Ladder extends TriggerVolume
# A climbable volume. The node's -Z points into the wall; `size.y` is the height, and the node
# sits at the foot. Walk into it to climb; jump to let go.

@export var rungs := true

func _init() -> void:
	super()
	size = Vector3(0.8, 4, 0.9)

func _enter_tree() -> void:
	if find_children("*", "CollisionShape3D", true, false).is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = Vector3(0, size.y * 0.5, size.z * 0.35)
		add_child(shape)
	super()

func _ready() -> void:
	add_to_group(&"ladder")
	if not rungs or not find_children("*", "MeshInstance3D", true, false).is_empty():
		return
	var steel := Build.paint("6a6f72", 0.85, 0.45)
	for x: float in [-0.26, 0.26]:
		Build.part(self, Build.tube(0.022, 0.022, size.y + 0.5, 8), steel, Vector3(x, size.y * 0.5 + 0.25, -0.08))
	for i in int(size.y / 0.32):
		Build.part(self, Build.tube(0.016, 0.016, 0.52, 8), steel, Vector3(0, 0.2 + i * 0.32, -0.08), Vector3(0, 0, 90))

func top_y() -> float:
	return global_position.y + size.y

func _entered(player: Player) -> void:
	player.motor.ladder = self

func _left(player: Player) -> void:
	if player.motor.ladder == self:
		player.motor.ladder = null
		# Off one and still on the next above it.
		for other: Ladder in get_tree().get_nodes_in_group(&"ladder"):
			if other != self and other.has_player():
				player.motor.ladder = other
