class_name CisternPool extends WaterVolume
# A pool that knows its bed, so caves below it stay dry. Put it in group "tidal" to ride the tide.

@export var bed := 0.0
## Ellipse inside which rock takes the glowing tide line: centre and radii on the ground plane.
@export var shore := Vector3.ZERO
@export var shore_radii := Vector3.ZERO

func _enter_tree() -> void:
	# The tide moves it, and two machines share its clock
	if is_in_group(&"tidal"):
		add_to_group(&"coop_local")

## As the player of this machine finds it: with two, the other may be swimming above the head of the one in the cave.
func surface_y() -> float:
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if Coop.mine(player) and player.motor.water == self and player.global_position.y < bed - 0.7:
			return -INF
	return global_position.y
