class_name BotBoss
# What a player works out about bosses after a try or two: keep out of reach, tear the plates
# off, burst the sacs, save the big shots for when they are open, jump the rings.

const RANGE := {&"brood": 13.0, &"foreman": 9.0}

static func aim(boss: Boss, from: Vector3) -> Vector3:
	if boss.open <= 0.0 and boss.can_hook():
		return boss.hook_point()
	var best := boss.aim_point()
	var near := INF
	for box: Hitbox in boss.model.hitboxes:
		if not is_instance_valid(box) or boss.lost.has(box.part):
			continue
		var wanted := box.collision_layer != 0 and (box.part in [&"weak", &"parasite", &"head"] or box.part.begins_with("core"))
		if boss is Brood and boss.open <= 0.0:
			wanted = box.collision_layer != 0 and box.part.begins_with("sac")
		var gap := from.distance_to(box.global_position)
		if wanted and gap < near:
			near = gap
			best = box.global_position
	return best

static func distance(boss: Boss, usual: float) -> float:
	# Opened up, it is worth stepping in with the breacher.
	return 4.5 if boss.open > 0.6 and boss is Foreman else RANGE.get(boss.id, usual)

static func wants_hook(player: Player, boss: Boss) -> bool:
	return boss.open <= 0.0 and boss.can_hook() and Game.loadout.has_weapon(&"grapple") and player.global_position.distance_to(boss.global_position) < 22.0

static func ring_arrives(player: Player) -> bool:
	for ring: ShockRing in player.get_tree().get_nodes_in_group(&"shock_ring"):
		var gap := Vector2(ring.global_position.x - player.global_position.x, ring.global_position.z - player.global_position.z).length() - ring._radius
		if gap > 0.0 and gap < ring.speed * 0.16:
			return true
	return false
