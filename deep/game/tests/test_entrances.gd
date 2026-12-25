extends Node
# Every entrance and every resident of every fight, in every level, has ground under it. Rock is only solid from outside:
# whoever starts inside it falls out of the world. An entrance that EncounterZone passes over for another is only named.
#   ENTRANCES=l3_cisterns run.sh test entrances   one level only

const DROP := 14.0

var bad: Array[String] = []
var _only := OS.get_environment("ENTRANCES").split(",", false)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://entrances_%d.json" % OS.get_process_id()
	SaveFile.erase()
	var done := {}
	for entry: Dictionary in Game.LEVELS + [Game.COURSE]:
		if done.has(entry.id) or not Game.has_level(entry.id) or _only and String(entry.id) not in _only:
			continue
		done[entry.id] = true
		await _level(entry.id)
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _level(id: StringName) -> void:
	Game.loadout = Loadout.new()
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.level_id = id
	var level: Level = (load(Game.level_path(id)) as PackedScene).instantiate()
	level.intro_cutscene = &""
	var spots := {}
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		for spot: Node3D in zone.find_children("*", "Marker3D", true, false):
			if not (spot is SpawnPoint and (spot as SpawnPoint).on_surface):
				spots[spot] = "entrance"
		for child in zone.get_children():
			if child is Enemy and not child is Skitter and not child is Boss:
				spots[child] = "resident"
	add_child(level)
	level.player.invulnerable = true
	for i in 3:
		await get_tree().physics_frame
	var space := level.get_world_3d().direct_space_state
	for spot: Node3D in spots:
		if not is_instance_valid(spot):
			continue
		var at := spot.global_position + Vector3.UP * 0.3
		if not _hollow(space, at):
			continue
		var what := "%s: no ground under the %s %s at %s" % [id, spots[spot], level.get_path_to(spot), at.snapped(Vector3.ONE * 0.1)]
		var others := spots.keys().filter(func(o: Node3D) -> bool: return is_instance_valid(o) and o.get_parent() == spot.get_parent() and spots[o] == "entrance" and EncounterZone._grounded(o))
		if spots[spot] == "entrance" and others:
			print("  %s: not used, the fight has %d others" % [what, others.size()])
		else:
			bad.append(what)
	print("entrances: %s, %d looked at" % [id, spots.size()])
	level.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame

func _hollow(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * DROP, Layers.WORLD)).is_empty()
