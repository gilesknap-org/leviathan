extends Node
# jump: swim at it and hold Jump: on it at the first try. push: only swim at it: neither on it nor under it.
# fall: come down into the water beside it, as from a bank, and hold Jump.
# under: lie on the bed beneath it while the tide goes out, then swim for it. The falling raft must not hold one there.

const TIDES := {low = 27.0, rising = 0.0, high = 9.0}
const LEVEL := "res://levels/l3_cisterns/l3_cisterns.tscn"

var player: Player
var level: Level
var bad := 0
var good := 0
var rock := 0
var _all := false

func play(args: PackedStringArray) -> void:
	var opt := {only = "", ways = "jump,push,fall,under"}
	for a in args:
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_all = opt.has("all")
	Settings.volatile = true
	SaveFile.path = "user://rafts_l3.json"
	SaveFile.erase()
	Game.level_id = &"l3_cisterns"
	get_tree().change_scene_to_file(LEVEL)
	for i in 20:
		await get_tree().physics_frame
	_take_over()
	for raft: CisternRaft in level.find_children("*", "CisternRaft", true, false):
		# Without what keeps one out from under it
		if opt.has("bare"):
			raft._collar.collision_layer = 0
		if opt.only and String(raft.name) not in opt.only.split(","):
			continue
		await _raft(raft, opt.ways.split(","))
	print("RAFTS %s: %d good, %d bad, %d from where there is only rock" % ["FAILED" if bad else "PASSED", good, bad, rock])

func _take_over() -> void:
	level = Game.level
	player = level.player
	player.invulnerable = true
	# The hollow's breath would blow one away from the raft at its mouth
	for wind: WindVolume in level.find_children("*", "WindVolume", true, false):
		wind.process_mode = Node.PROCESS_MODE_DISABLED
	# Whoever stays by the lake begins the last scene, which takes the controls away
	(level.get_node("Play/AtLake") as CisternFlag).monitoring = false

func _raft(raft: CisternRaft, ways: PackedStringArray, turn := 0) -> void:
	for way in ways:
		var was := [good, bad, rock]
		if way == "under":
			for k in 8 if raft.tidal else 0:
				await _dive(raft, k)
			print("RAFT %-10s %s: %d good, %d bad, %d rock" % [raft.name, way, good - was[0], bad - was[1], rock - was[2]])
			continue
		for tide: String in TIDES if raft.tidal else ["high"]:
			for k in 8:
				await _try(raft, tide, (k + turn) % 8, way)
		print("RAFT %-10s %s: %d good, %d bad, %d rock" % [raft.name, way, good - was[0], bad - was[1], rock - was[2]])

func _tick() -> void:
	await get_tree().physics_frame
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()

func _keys(forward: bool, jump: bool) -> void:
	for k: Array in [[&"move_forward", forward], [&"jump", jump]]:
		if k[1] != Input.is_action_pressed(k[0]):
			if k[1]:
				Input.action_press(k[0])
			else:
				Input.action_release(k[0])

## No tide leaps like this. Whoever stood on the raft would be flung by it, so first they are taken off, into the air.
func _off_it() -> void:
	player.global_position += Vector3.UP * 6.0
	player.velocity = Vector3.ZERO
	for i in 3:
		await _tick()

func _set_tide(tide: String) -> void:
	await _off_it()
	WorldFx.current.time = TIDES[tide]
	await _tick()

func _dive(raft: CisternRaft, side: int) -> void:
	_keys(false, false)
	await _set_tide("high")
	await _tick()
	var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * side / 8.0)
	var from := raft.global_position + out * raft.radius * (0.5 if side % 2 else 1.0)
	var bed := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP, from + Vector3.DOWN * 5.0, Layers.WORLD, [raft.get_rid()]))
	if not bed or raft.global_position.y - (bed.position as Vector3).y < 1.8:
		rock += 1
		return
	Input.action_press(&"crouch")
	player.global_position = (bed.position as Vector3) + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	player.motor.crouched = true
	player.motor.height = PlayerMotor.CROUCH_HEIGHT
	player.view.set_facing(atan2(-out.x, -out.z), 0.0)
	player.reset_physics_interpolation()
	# One swims there, and is let through on the way. Put down in the middle of it, one must not move before the raft has seen them
	player.set_physics_process(false)
	for i in 2:
		await _tick()
	player.set_physics_process(true)
	var floor_y: float = bed.position.y
	var low := INF
	for i in 600:
		await _tick()
		low = minf(low, player.global_position.y)
	Input.action_release(&"crouch")
	var lay := player.global_position
	var swim: CisternSwim = level.find_children("*", "CisternSwim", true, false)[0]
	var time := 0.0
	# Out from under it, or if there is a wall that way, the other way
	while time < 6.0 and (swim.under or player.global_position.distance_to(lay) < 0.8):
		player.view.set_facing(atan2(-out.x, -out.z) + (PI if fmod(time, 3.0) > 1.5 else 0.0), 0.0)
		_keys(true, true)
		await _tick()
		time += 1.0 / 60.0
		low = minf(low, player.global_position.y)
	_keys(false, false)
	var ok := time < 6.0 and low > floor_y - 0.6
	good += int(ok)
	bad += int(not ok)
	if not ok or _all:
		print("RAFT %s %s, under, side %d: bed %.1f, sank to %.1f, lay at %s, %s after %.1f s at %s, raft %s" % ["ok  " if ok else "BAD ", raft.name, side, floor_y, low, lay.snapped(Vector3.ONE * 0.1), "out" if ok else "HELD", time, player.global_position.snapped(Vector3.ONE * 0.1), raft.global_position.snapped(Vector3.ONE * 0.1)])

func _try(raft: CisternRaft, tide: String, side: int, way: String) -> void:
	_keys(false, false)
	await _set_tide(tide)
	await _tick()
	var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * side / 8.0)
	var water := raft.global_position.y - raft.ride
	var from := raft.global_position + out * (raft.radius + (2.6 if way == "fall" else 1.4))
	from.y = water - CisternSwim.FLOAT
	var space := player.get_world_3d().direct_space_state
	# Over the water from the middle of the raft, and down: whatever is in the way is rock
	var air := raft.global_position + Vector3.UP * 1.4
	var above := Vector3(from.x, air.y, from.z)
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(air, above + out * 0.4, Layers.WORLD, [raft.get_rid()]))
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(above, from, Layers.WORLD, [raft.get_rid()]))
	if ground:
		from.y = (ground.position as Vector3).y + 0.05
	if way == "fall" and from.y < water + 1.5:
		from.y = water + 1.5
	if wall or not player.motor._fits(from, PlayerMotor.STAND_HEIGHT):
		rock += 1
		return
	player.global_position = from
	player.velocity = -out * PlayerMotor.WALK if way == "fall" else Vector3.ZERO
	player.view.set_facing(atan2(out.x, out.z), 0.0)
	player.reset_physics_interpolation()
	if way != "fall":
		for i in 30:
			await _tick()
		if player.global_position.distance_to(from) > 1.5:
			# It was put down inside rock, which threw it out
			rock += 1
			return
	var climbs := 0
	var before := player.motor.mode
	var time := 0.0
	var on := false
	var under := false
	while time < 3.5 and not on:
		player.view.set_facing(atan2(player.global_position.x - raft.global_position.x, player.global_position.z - raft.global_position.z), 0.0)
		# Within reach of it: on firm ground a Jump held from further off is spent
		var near := Vector2(player.global_position.x - raft.global_position.x, player.global_position.z - raft.global_position.z).length() < raft.radius + 1.0
		_keys(climbs == 0, way != "push" and climbs == 0 and near)
		await _tick()
		time += 1.0 / 60.0
		var off := player.global_position - raft.global_position
		var flat := Vector2(off.x, off.z).length()
		if player.motor.mode == PlayerMotor.Mode.MANTLE and before != PlayerMotor.Mode.MANTLE:
			climbs += 1
		before = player.motor.mode
		on = player.motor.on_ground and off.y > -0.3 and off.y < 0.6 and flat < raft.radius
		under = under or flat < raft.radius - 0.15 and off.y < -0.9
	_keys(false, false)
	# And it carries one
	if on:
		for i in 20:
			await _tick()
		on = player.global_position.y > raft.global_position.y - 0.3
	# From a bank as high as the raft one simply walks on to it
	var ok := (not on or from.y > raft.global_position.y - 0.45) and not under if way == "push" else on and not under
	if not ok and not on and not under:
		var off := player.global_position - raft.global_position
		var rim := raft.global_position + Vector3.UP * 0.2
		if Vector2(off.x, off.z).length() < raft.radius + 1.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(rim + Vector3(off.x, 0, off.z), rim, Layers.WORLD, [raft.get_rid()])):
			rock += 1
			print("RAFT rock %s, %s %s tide, side %d: a stone higher than the raft is in between, at %s" % [raft.name, way, tide, side, player.global_position.snapped(Vector3.ONE * 0.1)])
			return
	good += int(ok)
	bad += int(not ok)
	if not ok or _all:
		print("RAFT %s %s, %s tide, side %d: %s%s after %.1f s, %d climbs, at %s, raft %s" % ["ok  " if ok else "BAD ", raft.name, "%s %s" % [way, tide], side, "on it" if on else "not on it",
			", was under it" if under else "", time, climbs, player.global_position.snapped(Vector3.ONE * 0.1), raft.global_position.snapped(Vector3.ONE * 0.1)])
