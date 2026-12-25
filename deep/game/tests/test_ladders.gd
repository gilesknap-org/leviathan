extends Node
# Every ladder of every level, up and down, with the button and the stick as a player has them: offered from wherever one can stand near
# either end, never without the button, on to the rungs and off them without a jolt or a wall in the eye, and left standing on a floor.
#   LADDERS=l5_engine run.sh headless --fixed-fps 60 --script res://tests/run_all.gd -- ladders   one level only, and every climb printed

const TICK := 1.0 / 60.0

var bad: Array[String] = []
var _only := OS.get_environment("LADDERS").split(",", false)
var _player: Player
var _name := ""
var _jolt := 0.0
var _last := Vector3.ZERO
var _walls := 0
var _when := ""
var _climbs := 0

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://ladders_%d.json" % OS.get_process_id()
	SaveFile.erase()
	var done := {}
	if not _only or "arena" in _only:
		await _arena()
	for entry: Dictionary in Game.LEVELS + [{id = &"coop_test"}]:
		if done.has(entry.id) or not Game.has_level(entry.id) or _only and String(entry.id) not in _only:
			continue
		done[entry.id] = true
		await _level(entry.id)
	_release()
	SaveFile.erase()
	SaveFile.path = old
	Game.loadout = Loadout.new()
	Game.flags = {warden_truce = false, revealed = false}
	print("     %d climbs" % _climbs)
	return bad

func _load(path: String) -> Level:
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"]})
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	var level: Level = (load(path) as PackedScene).instantiate()
	level.intro_cutscene = &""
	add_child(level)
	_player = level.player
	_player.invulnerable = true
	await _ticks(10)
	return level

func _level(id: StringName) -> void:
	Game.level_id = id
	var level := await _load(Game.level_path(id))
	for n: Node in level.find_children("*", "EncounterZone", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for ladder: Ladder in level.find_children("*", "Ladder", true, false):
		_name = "%s/%s" % [id, ladder.name]
		await _both_ways(ladder)
	level.queue_free()
	await _ticks(3)

# ---- one ladder --------------------------------------------------------

func _both_ways(ladder: Ladder) -> void:
	var floors := ladder.floors()
	var foot := _spots(ladder, 0.0, true)
	var head := _spots(ladder, floors[0].y, false) if floors else ([] as Array[Vector3])
	print("     %s: %d places at the foot, %d at the head, floor at %s" % [_name, foot.size(), head.size(), floors[0].snappedf(0.01) if floors else "none"])
	if foot.is_empty():
		bad.append("%s: nowhere to stand at the foot" % _name)
	if floors:
		var landing := ladder.to_global(floors[0])
		if landing not in head:
			head.append(landing)
		if not _roomy(landing):
			bad.append("%s: climbs out where one cannot walk on, %s" % [_name, landing.snappedf(0.01)])
	for i in foot.size():
		await _climb(ladder, foot[i], true, [&"", &"sprint"][i % 2], i % 3)
	for i in head.size():
		await _climb(ladder, head[i], false, [&"", &"sprint", &"crouch"][i % 3], i % 2)

## Where somebody might come from: an arc of places with a floor, room to stand, and nothing solid on the way to the rungs.
func _spots(ladder: Ladder, up: float, below: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var middle := ladder.line(up)
	var space := ladder.get_world_3d().direct_space_state
	for far: float in [0.8, 1.35, 1.75]:
		for degrees: float in ([0, 40, -40, 80, -80, 130, -130] if below else [180, 140, -140, 100, -100, 60, -60, 0]):
			var at := middle + Basis(Vector3.UP, ladder.facing() + deg_to_rad(degrees)) * Vector3(0, 0, far)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 0.7, Layers.WORLD))
			if not hit or hit.normal.y < 0.75:
				continue
			at = hit.position + Vector3.UP * 0.03
			if not below and absf(at.y - middle.y) > 0.5:
				continue
			if not _player.motor._fits(at, PlayerMotor.STAND_HEIGHT):
				continue
			if not ladder.open(ladder.to_local(at), ladder.to_local(middle), not below):
				continue
			out.append(at)
	return out

## Whether one can walk away from here, a step at a time, round whatever stands about.
func _roomy(at: Vector3) -> bool:
	var space := _player.get_world_3d().direct_space_state
	var next: Array[Vector3] = [at]
	var seen := {}
	while next:
		var from: Vector3 = next.pop_front()
		if (from - at).slide(Vector3.UP).length() > 2.0:
			return true
		for i in 8:
			var to := from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 0.25
			var key := ((to - at) * 4.0).round()
			if seen.has(key):
				continue
			seen[key] = true
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.5, to + Vector3.DOWN * 0.5, Layers.WORLD))
			if hit and _player.motor._fits(hit.position + Vector3.UP * 0.05, PlayerMotor.STAND_HEIGHT):
				next.append(hit.position + Vector3.UP * 0.02)
	return false

func _climb(ladder: Ladder, from: Vector3, upwards: bool, hold: StringName, look: int) -> void:
	_climbs += 1
	var what := "%s %s from %s%s" % [_name, "up" if upwards else "down", from.snappedf(0.01), " with " + hold if hold else ""]
	_release()
	_player.place(Transform3D(Basis.IDENTITY, from))
	var to := (ladder.line(0.0) - from) * Vector3(1, 0, 1)
	# As people look: at it, at its foot, or up it. At the head level or down.
	_player.view.set_facing(atan2(-to.x, -to.z), ([0.0, -0.5, 0.4] if upwards else [-0.35, -0.9])[look])
	await _ticks(20)
	if _player.global_position.distance_to(from) > 0.5:
		return
	if _player.interact.target != ladder:
		bad.append("%s: not offered (looking at %s)" % [what, _player.interact.target])
		return
	if hold == &"sprint" and upwards:
		# Walked into, it is a wall like any other.
		Input.action_press(&"move_forward")
		await _ticks(25)
		if _player.motor.mode == PlayerMotor.Mode.LADDER:
			bad.append("%s: got on without the button" % what)
			return
		Input.action_release(&"move_forward")
		await _ticks(5)
		if _player.global_position.y < from.y - 0.3 or _player.interact.target != ladder:
			_release()
			return
	_last = _player.global_position
	_jolt = 0.0
	_walls = 0
	Input.action_press(&"interact")
	await _ticks(2)
	Input.action_release(&"interact")
	if _player.motor.mode != PlayerMotor.Mode.LADDER:
		bad.append("%s: the button does nothing" % what)
		return
	Input.action_press(&"move_forward" if upwards else &"move_back")
	if hold:
		Input.action_press(hold)
	var time := 0.0
	var floors := ladder.floors()
	while _player.motor.mode == PlayerMotor.Mode.LADDER and time < 14.0:
		await _tick()
		time += TICK
		if upwards and not floors and _player.motor.climbing.rate == 0.0 and time > 1.0:
			break
	Input.action_release(&"crouch")
	if upwards and not floors:
		# A rope from nowhere: up to its end, and down again.
		if ladder.size.y - _player.motor.climbing.up > 2.2:
			bad.append("%s: stuck %.1f m up" % [what, _player.motor.climbing.up])
		Input.action_release(&"move_forward")
		Input.action_press(&"move_back")
		while _player.motor.mode == PlayerMotor.Mode.LADDER and time < 30.0:
			await _tick()
			time += TICK
		upwards = false
	_release()
	if _player.motor.mode == PlayerMotor.Mode.LADDER:
		bad.append("%s: still on it after %.0f s, %.2f m up" % [what, time, _player.motor.climbing.up])
		return
	var ended := _player.global_position
	for i in 45:
		await _tick()
	var up := ladder.to_local(_player.global_position).y
	var want: float = floors[0].y if upwards else 0.0
	if absf(up - want) > 0.45 or not _player.is_on_floor():
		bad.append("%s: ends %.2f m up instead of %.2f, on a floor %s" % [what, up, want, _player.is_on_floor()])
	elif _player.global_position.distance_to(ended) > 0.7:
		bad.append("%s: put down at %s, and slid to %s" % [what, ended.snappedf(0.01), _player.global_position.snappedf(0.01)])
	if _jolt > 0.17:
		bad.append("%s: %.2f m in one tick, %s" % [what, _jolt, _when])
	if _walls > 0:
		bad.append("%s: the eye in a wall for %d ticks" % [what, _walls])
	if _only:
		print("       %s: %.1f s, fastest %.1f m/s" % [what, time, _jolt / TICK])

func _tick() -> void:
	await get_tree().physics_frame
	var at := _player.global_position
	if at.distance_to(_last) > _jolt and _player.motor.mode == PlayerMotor.Mode.LADDER:
		_jolt = at.distance_to(_last)
		_when = "%s, %s, %.2f m up" % [Climbing.Part.keys()[_player.motor.climbing.part], PlayerMotor.Mode.keys()[_player.motor.mode], _player.motor.climbing.up]
	_last = at
	var ball := SphereShape3D.new()
	ball.radius = 0.07
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at + Vector3.UP * _player.motor.eye
	query.collision_mask = Layers.WORLD
	if _player.get_world_3d().direct_space_state.intersect_shape(query, 1):
		_walls += 1

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"interact", &"sprint", &"crouch", &"jump"]:
		Input.action_release(action)

# ---- the rules, on the ladder of the arena -----------------------------

func _arena() -> void:
	var level := await _load("res://tests/arena.tscn")
	var ladder: Ladder = level.find_children("*", "Ladder", true, false)[0]
	_name = "arena"
	await _both_ways(ladder)
	var foot := ladder.line(0.03) + ladder.global_basis.z * 0.6
	var motor := _player.motor
	# Letting go, by either button
	for button: StringName in [&"jump", &"interact"]:
		await _get_on(ladder, foot)
		Input.action_press(&"move_forward")
		await _ticks(30)
		Input.action_release(&"move_forward")
		var up := motor.climbing.up
		Input.action_press(button)
		await _ticks(2)
		_release()
		if up < 0.6 or motor.mode != PlayerMotor.Mode.WALK:
			bad.append("arena: %s does not let go, %.1f m up" % [button, up])
		await _ticks(60)
		if not _player.is_on_floor() or _player.global_position.y > 0.2 or motor.mode != PlayerMotor.Mode.WALK:
			bad.append("arena: after letting go with %s at %s" % [button, _player.global_position])
	# Hands off the stick: it hangs there, with both hands on, for as long as one likes
	await _get_on(ladder, foot)
	Input.action_press(&"move_forward")
	await _ticks(23)
	Input.action_release(&"move_forward")
	await _ticks(25)
	var hung := motor.climbing.up
	await _ticks(60)
	if absf(motor.climbing.up - hung) > 0.001 or motor.mode != PlayerMotor.Mode.LADDER:
		bad.append("arena: does not hang still, %.2f then %.2f" % [hung, motor.climbing.up])
	for side in 2:
		if fposmod(ladder.grip(side, hung, Climbing.HANDS).x, 1.0) > 0.03 and ladder.grip(side, hung, Climbing.HANDS).x < 0.97:
			bad.append("arena: hangs with a hand in the air")
	# A blow does not knock one off, a scene leaves one hanging, and being put elsewhere ends it
	_player.invulnerable = false
	_player.take_hit(Hit.make(5.0, &"claw", null, _player.global_position, Vector3.RIGHT))
	_player.invulnerable = true
	_player.set_control(false)
	Input.action_press(&"move_forward")
	await _ticks(30)
	if motor.mode != PlayerMotor.Mode.LADDER or absf(motor.climbing.up - hung) > 0.001:
		bad.append("arena: a blow or a scene moves somebody on a ladder")
	_release()
	_player.set_control(true)
	_player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 10)))
	await _ticks(10)
	if motor.mode != PlayerMotor.Mode.WALK or _player.global_position.distance_to(Vector3(0, 0, 10)) > 0.3:
		bad.append("arena: put down elsewhere while climbing, and is at %s, mode %d" % [_player.global_position, motor.mode])
	# Somebody in the way at the top
	var stood := ladder.to_global(ladder.floors()[0])
	var other := CharacterBody3D.new()
	other.collision_layer = Layers.ENEMY
	other.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	other.add_child(shape)
	level.add_child(other)
	other.global_position = stood
	await _ticks(2)
	await _get_on(ladder, foot)
	Input.action_press(&"move_forward")
	await _ticks(180)
	_release()
	if motor.mode != PlayerMotor.Mode.WALK or absf(_player.global_position.y - stood.y) > 0.3:
		bad.append("arena: with somebody at the top, left at %s, mode %d" % [_player.global_position, motor.mode])
	other.queue_free()
	# A lid on it: up to the lid, no further, and out once it opens
	var lid: StaticBody3D = level.call("solid", Vector3(4, 0.2, 5), ladder.to_global(Vector3(0, ladder.floors()[0].y + 0.1, -0.2)), null)
	await _ticks(2)
	await _get_on(ladder, foot)
	Input.action_press(&"move_forward")
	await _ticks(150)
	if motor.mode != PlayerMotor.Mode.LADDER or _player.global_position.y + 1.7 > lid.global_position.y:
		bad.append("arena: under a lid at %s, mode %d" % [_player.global_position, motor.mode])
	lid.free()
	await _ticks(150)
	if motor.mode != PlayerMotor.Mode.WALK or absf(_player.global_position.y - stood.y) > 0.3:
		bad.append("arena: the lid opened, and still at %s, mode %d" % [_player.global_position, motor.mode])
	_release()
	level.queue_free()
	await _ticks(3)

func _get_on(ladder: Ladder, from: Vector3) -> void:
	_release()
	_player.place(Transform3D(Basis(Vector3.UP, ladder.facing()), from))
	await _ticks(25)
	Input.action_press(&"interact")
	await _ticks(2)
	Input.action_release(&"interact")
	await _ticks(35)
	if _player.motor.mode != PlayerMotor.Mode.LADDER or _player.motor.climbing.part != Climbing.Part.HOLD:
		bad.append("arena: cannot get on, target %s, mode %d" % [_player.interact.target, _player.motor.mode])
