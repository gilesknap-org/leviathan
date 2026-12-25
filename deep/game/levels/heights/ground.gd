class_name HeightsGround extends CisternGround
# As in the Cisterns, but under the boards does not count as beside you: the pier is only 2.2 m above the sand.

func _walks(e: Enemy, from: Vector3, player: Player) -> bool:
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, from, player.global_position, true, e.agent.navigation_layers)
	return not path.is_empty() and path[0].distance_to(from) < 3.0 and path[-1].distance_to(player.global_position) < 3.0 \
		and absf(path[0].y - from.y) < 1.4 and absf(path[-1].y - player.global_position.y) < 1.4
