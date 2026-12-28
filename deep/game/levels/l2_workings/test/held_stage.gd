extends Node
# See held.gd.

const AWAY := 2.4
## Out is this far from where one was held: more than a pocket is wide.
const FREE := 3.2
const KEYS: Array[StringName] = [&"move_forward", &"jump", &"crouch", &"sprint"]

var me: Player
## A pen is put round each place first, which must be found.
var prove := false
## The middle of the room, if given: only who has three open metres towards it may start, for outside the rock is room as well.
var middle := Vector3.INF
var bad := 0
## Bodies that were not where they had been put: the level had moved them, or there is no floor. What is said of such a place is void.
var void_ := 0

func play(args: PackedStringArray) -> int:
	Settings.volatile = true
	SaveFile.path = "user://held_l2_%d.json" % OS.get_process_id()
	Game.level_id = &"l2_workings"
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	if "two" in args:
		# As it is laid out for two, without the other one
		var wrong := Coop.open_game(20000 + OS.get_process_id() % 9000)
		if wrong:
			push_error(wrong)
			return 1
		Coop.paired = true
	get_tree().change_scene_to_file("res://levels/l2_workings/l2_workings.tscn")
	await _ticks(20)
	Story.stop()
	me = Game.level.player
	me.invulnerable = true
	# It would look for the fights taken away here, and put bodies elsewhere
	Game.level.set_physics_process(false)
	for kind: String in ["EncounterZone", "Enemy"]:
		for node in Game.level.find_children("*", kind, true, false):
			node.queue_free()
	for ways in Game.level.find_children("*", "LiftWays", true, false):
		ways.set_physics_process(false)
	await _ticks(20)
	for a in args:
		if a == "prove":
			prove = true
		if a.begins_with("middle="):
			var m := a.trim_prefix("middle=").split_floats(",")
			middle = Vector3(m[0], m[1], m[2])
		if a.begins_with("at="):
			for spot in a.trim_prefix("at=").split(";"):
				var at := spot.split_floats(",")
				await _place(Vector3(at[0], at[1], at[2]))
		if a.begins_with("floor="):
			var f := a.trim_prefix("floor=").split_floats(",")
			await _floor(Vector3(f[0], f[1], f[2]), f[3], f[4], int(f[5]), int(f[6]))
	print("HELD %d bad, %d void%s" % [bad, void_, ", laid out for two" if Game.level.get_node_or_null(^"Play/PairCulvert") else ""])
	return bad + void_

## Below the yard the level puts back up whoever stands lower than the lift: it has to be down there first.
func _lift(y: float) -> void:
	var lift: WorkingsLift = Game.level.lift
	var stop := 0
	while y < WorkingsLift.STOPS[stop] - 3.0 or (stop == 0 and y < -11.0):
		stop += 1
	if lift.stop != stop:
		lift.load_state(stop)
		await _ticks(5)

## Every place on a round floor where a body can stand, `step` apart; share `part` of `parts`, to run several side by side.
func _floor(at: Vector3, radius: float, step: float, part: int, parts: int) -> void:
	middle = at
	await _lift(at.y)
	var stood := 0
	var gone := 0
	var held: Array[Vector3] = []
	var hop: Array[Vector3] = []
	var low: Array[Vector3] = []
	var n := int(radius / step)
	for x in range(-n, n + 1):
		if posmod(x, parts) != part:
			continue
		for z in range(-n, n + 1):
			var over := at + Vector3(x, 0, z) * step
			if over.distance_to(at) > radius:
				continue
			var from := _stand(over, at.y, false)
			if from == Vector3.INF:
				continue
			me.place(Transform3D(Basis.IDENTITY, from))
			await _ticks(25)
			var spot := me.global_position
			if spot.distance_to(from) > 2.4 or not me.motor.on_ground:
				gone += 1
				continue
			stood += 1
			var out := await _out(spot, Vector3.ZERO)
			if out == 0:
				held.append(spot)
				print("HELD   cannot leave %s" % spot.snapped(Vector3.ONE * 0.01))
			elif out == 2:
				hop.append(spot)
				print("HELD   only by a jump from %s" % spot.snapped(Vector3.ONE * 0.01))
			elif out == 3:
				low.append(spot)
				print("HELD   only crouched from %s" % spot.snapped(Vector3.ONE * 0.01))
	# A body was put there; can one get there from the open floor?
	var asked: Array[Vector3] = []
	for spot in held:
		if asked.all(func(a: Vector3) -> bool: return a.distance_to(spot) > 0.6):
			asked.append(spot)
			await _place(spot, false)
	if stood < 20:
		void_ += 1
	print("HELD floor at %s, part %d of %d: stood at %d places, %d had no floor, held at %d, out only by a jump at %d, only crouched at %d" % [at, part, parts, stood, gone, held.size(), hop.size(), low.size()])

## `must`: that no body comes near voids the answer. Else it is the answer: nobody gets there.
func _place(at: Vector3, must := true) -> void:
	await _lift(at.y)
	if prove:
		_pen(at)
	var tried := 0
	var close := 0
	var moved := 0
	var stuck: Array[Vector3] = []
	var hop: Array[Vector3] = []
	var low: Array[Vector3] = []
	var entries: Array[Array] = []
	for turn in 24:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 24.0)
		for side: float in [-0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75]:
			var from := at - way * AWAY + way.cross(Vector3.UP) * side
			for how: String in ["walk", "jump", "creep", "hop"]:
				entries.append([from, way, how])
	for x in range(-7, 8):
		for z in range(-7, 8):
			entries.append([at + Vector3(x, 0, z) * 0.2, Vector3.ZERO, "fall"])
	for entry: Array in entries:
		var from := _stand(entry[0], at.y, entry[2] == "fall")
		if from == Vector3.INF or (not prove and not _open(from, entry[2] != "fall")):
			continue
		tried += 1
		me.place(Transform3D(Basis.IDENTITY, from))
		await _ticks(3)
		if me.global_position.distance_to(from) > 1.0:
			moved += 1
			continue
		if entry[2] == "fall":
			await _ticks(50)
		else:
			await _go(entry[1], 50, entry[2] in ["jump", "hop"], entry[2] in ["creep", "hop"])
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
		elif out == 3:
			low.append(spot)
	bad += stuck.size()
	if (close == 0 and must) or moved * 4 > tried or tried == 0:
		void_ += 1
		print("HELD VOID at %s: %d of %d bodies were moved away by the level, %d came near" % [at, moved, tried, close])
	print("HELD at %s: %d ways in, %d ended within a metre, held %d times, out only by a jump %d times%s, only crouched %d times%s" % [at, tried, close, stuck.size(), hop.size(), _first(hop), low.size(), _first(low)])

func _first(spots: Array[Vector3]) -> String:
	return "" if spots.is_empty() else ", as at %s" % spots[0].snapped(Vector3.ONE * 0.01)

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

## 1: walks out. 2: only by jumping. 3: only crouched, as they came in. 0: held for good.
func _out(spot: Vector3, came: Vector3) -> int:
	var back := -came if came else Vector3.FORWARD
	for kind in [1, 2, 2, 3]:
		for turn: int in [0, 1, -1, 2, -2, 3, -3, 4, 5, -5, 6, -6, 7, -7, 8, -4]:
			var way := back.rotated(Vector3.UP, TAU * turn / 16.0)
			me.view.set_facing(atan2(-way.x, -way.z))
			Input.action_press(&"move_forward")
			if kind == 3:
				Input.action_press(&"crouch")
			for i in (130 if kind == 3 or me.motor.crouched else 55):
				if kind == 2 and i == 8:
					Input.action_press(&"jump")
				await get_tree().physics_frame
				if me.global_position.distance_to(spot) > FREE:
					break
			for key in KEYS:
				Input.action_release(key)
			if me.global_position.distance_to(spot) > FREE:
				return kind
			await _ticks(2)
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

## In the open: on the ground, and one can walk three metres some way. Behind ribs and rock is room too, but nobody starts there.
func _open(feet: Vector3, ground: bool) -> bool:
	if ground and me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 0.5, me.collision_mask, [me.get_rid()])).is_empty():
		return false
	var ask := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = PlayerMotor.RADIUS
	shape.height = PlayerMotor.STAND_HEIGHT - 0.4
	ask.shape = shape
	ask.collision_mask = me.collision_mask
	ask.exclude = [me.get_rid()]
	ask.transform.origin = feet + Vector3.UP * (PlayerMotor.STAND_HEIGHT * 0.5 + 0.22)
	for turn in 16:
		ask.motion = Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 16.0) * 3.0
		if middle != Vector3.INF and ask.motion.dot((middle - feet).normalized()) < 2.4:
			continue
		# From behind, rock lets everything through: so a look back as well
		var look := PhysicsRayQueryParameters3D.create(ask.transform.origin + ask.motion, ask.transform.origin, me.collision_mask, [me.get_rid()])
		var space := me.get_world_3d().direct_space_state
		if space.cast_motion(ask)[0] >= 1.0 and space.intersect_ray(look).is_empty():
			return true
	return false

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
