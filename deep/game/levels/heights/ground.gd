class_name HeightsGround extends CisternGround
# As in the Cisterns, with two differences: under the boards does not count as beside you (the pier is only 2.2 m above the
# sand), and whoever wanders out of `pen` while the player is in it comes back by an entrance, though it could have walked.

## Size of a box round this node; zero for none.
@export var pen := Vector3.ZERO

func _walks(e: Enemy, from: Vector3, player: Player) -> bool:
	if pen and _penned(player.global_position) and not _penned(from):
		return false
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, from, player.global_position, true, e.agent.navigation_layers)
	return not path.is_empty() and path[0].distance_to(from) < 3.0 and path[-1].distance_to(player.global_position) < 3.0 \
		and absf(path[0].y - from.y) < 1.4 and absf(path[-1].y - player.global_position.y) < 1.4

func _penned(at: Vector3) -> bool:
	return AABB(-pen * 0.5, pen).has_point(to_local(at))
