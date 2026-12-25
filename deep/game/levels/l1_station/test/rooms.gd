extends Node
# The real puzzle rooms where the level puts them: a doorway clear for 1.3 m (frames and jambs narrow it), a flush floor, solved by their own moves,
# the shaft door thaws, and no name the level looks up is also a node inside a puzzle.

const NAMES: Array[String] = ["PumpFight", "CommonFight", "ShopFight", "HubAmbush", "TunnelFight", "CheckGallery", "CheckPumps", "CsPower", "DoorBridge",
	"DoorShaft", "MainSwitch", "BoardOff", "BoardOn", "Waltz", "World"]

var bad := 0

func play(_args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://rooms_l1.json"
	SaveFile.erase()
	Game.level_id = &"l1_station"
	Game.loadout = Loadout.new()
	get_tree().change_scene_to_file("res://levels/l1_station/l1_station.tscn")
	for i in 30:
		await get_tree().physics_frame
	Story.stop()
	for i in 90:
		await get_tree().physics_frame
	var level := Game.level as Level
	level.player.invulnerable = true
	var rooms := level.find_children("*", "PuzzleRoom", true, false)
	for title in NAMES:
		var same := level.find_children(title, "", true, false)
		_check(same.size() == 1, "%d nodes called %s" % [same.size(), title])
	var thaw := level.find_child("DoorShaft", true, false) as Door
	_check(thaw.locked(), "the shaft door is frozen at first")
	for room: PuzzleRoom in rooms:
		_check(room.built(), "%s is the real one" % room.id)
		for door: Door in level.find_children("*", "Door", true, false):
			if door.global_position.distance_to(room.global_position) < 2.0:
				door.open()
		for i in 60:
			await get_tree().physics_frame
		print("ROOMS      %s %s a sill of its own" % [room.id, "laid" if room.has_node("Sill") else "needed no"])
		_doorway(room)
		room.get_child(0).call("solve")
		var seconds := 0.0
		while not Game.flag(StringName("puzzle_" + room.id)) and seconds < 90.0:
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
		_check(seconds < 90.0, "%s solved by its own moves in %.0f s" % [room.id, seconds])
	_check(not thaw.locked(), "the shaft door has thawed")
	print("ROOMS %s: %d rooms, %d bad" % ["FAILED" if bad or rooms.size() != 2 else "PASSED", rooms.size(), bad])

func _doorway(room: PuzzleRoom) -> void:
	var space := room.get_world_3d().direct_space_state
	# The player's own body, pushed through along five lines, 1.3 m from edge to edge
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.75
	for x: float in [-0.31, -0.15, 0.0, 0.15, 0.31]:
		var push := PhysicsShapeQueryParameters3D.new()
		push.shape = body
		push.transform = Transform3D(Basis.IDENTITY, room.to_global(Vector3(x, 0.93, 1.3)))
		push.motion = room.global_basis * Vector3(0, 0, -3.0)
		push.collision_mask = Layers.WORLD
		var free: float = space.cast_motion(push)[0]
		var by := ""
		if free < 0.99:
			push.transform.origin += push.motion * minf(free + 0.02, 1.0)
			for hit in space.intersect_shape(push, 3):
				by += " %s/%s" % [hit.collider.get_parent().name, hit.collider.name]
				if hit.collider is CollisionObject3D:
					by += ":%s" % (hit.collider as CollisionObject3D).shape_owner_get_owner((hit.collider as CollisionObject3D).shape_find_owner(hit.shape)).name
		_check(free >= 0.99, "%s doorway at %+.2f m: %.2f of 3 m free%s" % [room.id, x, free * 3.0, by])
	var steps := ""
	var low := INF
	var high := -INF
	for i in 27:
		var at := room.to_global(Vector3(0, 0.5, 1.3 - i * 0.1))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.5, Layers.WORLD))
		var y: float = hit.position.y - room.global_position.y if hit else -1.0
		low = minf(low, y)
		high = maxf(high, y)
		if absf(y) > 0.03:
			steps += " %+.1f:%.2f" % [1.3 - i * 0.1, y]
	_check(low > -0.05 and high < 0.05, "%s floor through the door between %+.3f and %+.3f m%s" % [room.id, low, high, steps])

func _check(good: bool, what: String) -> void:
	if not good:
		bad += 1
	print("ROOMS %s  %s" % ["ok " if good else "BAD", what])
