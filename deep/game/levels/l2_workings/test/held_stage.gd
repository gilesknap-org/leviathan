extends Node
# See held.gd.

const AWAY := 2.4
const FREE := 1.3
const KEYS: Array[StringName] = [&"move_forward", &"jump", &"crouch"]

var me: Player
## A pen is put round each place first, which must be found.
var prove := false
var bad := 0

func play(args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://held_l2_%d.json" % OS.get_process_id()
	Game.level_id = &"l2_workings"
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	get_tree().change_scene_to_file("res://levels/l2_workings/l2_workings.tscn")
	await _ticks(20)
	Story.stop()
	me = Game.level.player
	me.invulnerable = true
	for kind: String in ["EncounterZone", "Enemy"]:
		for node in Game.level.find_children("*", kind, true, false):
			node.queue_free()
	await _ticks(20)
	for a in args:
		if a == "prove":
			prove = true
		if a.begins_with("at="):
			for spot in a.trim_prefix("at=").split(";"):
				var at := spot.split_floats(",")
				await _place(Vector3(at[0], at[1], at[2]))
	print("HELD %d bad" % bad)

func _place(at: Vector3) -> void:
	if prove:
		_pen(at)
	var tried := 0
	var close := 0
	var stuck: Array[Vector3] = []
	var hop: Array[Vector3] = []
	var entries: Array[Array] = []
	for turn in 24:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 24.0)
		for side: float in [-0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75]:
			var from := at - way * AWAY + way.cross(Vector3.UP) * side
			for how: String in ["walk", "jump", "creep"]:
				entries.append([from, way, how])
	for x in range(-7, 8):
		for z in range(-7, 8):
			entries.append([at + Vector3(x, 0, z) * 0.2, Vector3.ZERO, "fall"])
	for entry: Array in entries:
		var from := _stand(entry[0], at.y, entry[2] == "fall")
		if from == Vector3.INF:
			continue
		tried += 1
		me.place(Transform3D(Basis.IDENTITY, from))
		await _ticks(3)
		if entry[2] == "fall":
			await _ticks(50)
		else:
			await _go(entry[1], 50, entry[2] == "jump", entry[2] == "creep")
		if me.global_position.distance_to(at) > 2.2:
			continue
		var spot := me.global_position
		close += int(((spot - at) * Vector3(1, 0, 1)).length() < 1.0)
		var out := await _out(spot, entry[1])
		if out == 0:
			stuck.append(spot)
			print("HELD   %s in from %s: cannot leave %s" % [entry[2], from.snapped(Vector3.ONE * 0.01), spot.snapped(Vector3.ONE * 0.01)])
		elif out == 2:
			hop.append(spot)
	bad += stuck.size()
	print("HELD at %s: %d ways in, %d ended within a metre, held %d times, out only by a jump %d times%s" % [at, tried, close, stuck.size(), hop.size(), "" if hop.is_empty() else ", as at %s" % hop[0].snapped(Vector3.ONE * 0.01)])

func _pen(at: Vector3) -> void:
	for turn in 4:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 14.0, 0.3)
		shape.shape = box
		body.add_child(shape)
		Game.level.add_child(body)
		body.global_transform = Transform3D(Basis(Vector3.UP, TAU * turn / 4.0), at + Vector3(0, 0, 0.65).rotated(Vector3.UP, TAU * turn / 4.0))

## 1: walks out. 2: only by jumping. 0: neither.
func _out(spot: Vector3, came: Vector3) -> int:
	var back := -came if came else Vector3.FORWARD
	for kind in [1, 2]:
		for turn: int in [0, 1, -1, 2, -2, 3, -3, 4, 5, -5, 6, -6, 7, -7, 8, -4]:
			await _go(back.rotated(Vector3.UP, TAU * turn / 16.0), 40, kind == 2, false)
			if me.global_position.distance_to(spot) > FREE:
				return kind
	return 0

func _go(way: Vector3, ticks: int, jump: bool, creep: bool) -> void:
	me.view.set_facing(atan2(-way.x, -way.z))
	Input.action_press(&"move_forward")
	if creep:
		Input.action_press(&"crouch")
	for i in ticks:
		if jump and i == 8:
			Input.action_press(&"jump")
		await get_tree().physics_frame
	for key in KEYS:
		Input.action_release(key)
	await _ticks(2)

## Where a body has room at this place: on the ground near the height asked for, or up in the air over it.
func _stand(from: Vector3, floor_y: float, high: bool) -> Vector3:
	var space := me.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = PlayerMotor.RADIUS
	shape.height = PlayerMotor.STAND_HEIGHT
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.collision_mask = me.collision_mask
	ask.exclude = [me.get_rid()]
	for lift: float in ([2.6, 2.0, 1.4, 0.8] if high else [0.05, 0.3, 0.6, 1.0, 1.5, 2.0, -0.5, -1.0]):
		var feet := Vector3(from.x, floor_y + lift, from.z)
		ask.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (PlayerMotor.STAND_HEIGHT * 0.5 + 0.02))
		if space.intersect_shape(ask, 1).is_empty():
			return feet
	return Vector3.INF

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
