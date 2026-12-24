class_name CisternPool extends WaterVolume
# A pool that knows its bed, so caves below it stay dry. Put it in group "tidal" to ride the tide.

@export var bed := 0.0
## Ellipse inside which rock takes the glowing tide line: centre and radii on the ground plane.
@export var shore := Vector3.ZERO
@export var shore_radii := Vector3.ZERO

func surface_y() -> float:
	for player: Player in get_tree().get_nodes_in_group(&"player"):
		if player.motor.water == self and player.global_position.y < bed - 0.7:
			return -INF
	return global_position.y
