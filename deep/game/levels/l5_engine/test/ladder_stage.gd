extends Node
# See leap.gd -- ladder: the ladder to the drill deck and the hook to the crown, one key at a time.

func play(args: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://ladder_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"
	Game.set_flag(&"l5_seen")
	get_tree().change_scene_to_file("res://levels/l5_engine/l5_engine.tscn")
	for i in 40:
		await get_tree().physics_frame
	var player := (Game.level as Level).player
	player.invulnerable = true
	for n: Node in Game.level.find_children("*", "EncounterZone", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var e60 := Vector3(0.866, 0, 0.5)
	var s60 := Vector3(0.5, 0, -0.866)
	if args:
		await _hooks(player, Array(args), e60, s60)
		return
	# What floor there is about the foot
	for r: float in [27.0, 28.0, 28.5, 29.0, 29.4, 29.7, 30.0, 30.3, 30.6, 31.0]:
		var line := ""
		for l: float in [-3.0, -2.0, -1.5, -1.1, -0.7, 0.0, 1.0]:
			var at := e60 * r + s60 * l + Vector3.UP * 9.0
			var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0, Layers.WORLD))
			line += " %6.2f" % (hit.position.y if hit else -9.0)
		print("LADDER floor r %.1f:%s" % [r, line])
	for from: Vector3 in [e60 * 29.85 + s60 * -1.1, e60 * 28.6 + s60 * -1.1, e60 * 29.35 + s60 * -2.6, e60 * 29.35 + s60 * 0.8, e60 * 27.0 + s60 * -1.1]:
		player.velocity = Vector3.ZERO
		player.global_position = from + Vector3.UP * 8.15
		player.reset_physics_interpolation()
		await _wait(0.4)
		# Walk up to it, then face the way it is climbed and hold forward
		var ladder: Node3D = Game.level.get_node("Play/DeckLadder")
		var to := ladder.global_position + ladder.global_basis.z * 0.45 - player.global_position
		player.view.set_facing(atan2(-to.x, -to.z), 0.0)
		var t := 0.0
		Input.action_press(&"move_forward")
		var log_ := ""
		var on := false
		while t < 7.0 and player.global_position.y < 17.0:
			var gap := (ladder.global_position + ladder.global_basis.z * 0.45 - player.global_position) * Vector3(1, 0, 1)
			on = on or gap.length() < 0.3 or player.motor.mode == PlayerMotor.Mode.LADDER
			if on:
				var into := -ladder.global_basis.z
				player.view.set_facing(atan2(-into.x, -into.z), 0.0)
			elif gap.length() > 0.3:
				player.view.set_facing(atan2(-gap.x, -gap.z), 0.0)
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if int(t * 60.0) % 40 == 0:
				log_ += " (%.1f,%.1f,%.1f m%d)" % [player.global_position.x, player.global_position.y, player.global_position.z, player.motor.mode]
		await _wait(0.8)
		Input.action_release(&"move_forward")
		await _wait(0.3)
		print("LADDER from %s: at %s after %.1f s%s" % [from.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1), t, log_])
	await _hook(player, "HookCrown", Vector3(-0.5, 40, -10.5), [Vector3(-2.5, 33.2, -11), Vector3(-2.5, 33.2, -12.5), Vector3(-3.5, 33.2, -11.5)])
	await _hooks(player, ["HookDeck0", "HookDeck1", "HookDeck2", "HookPump"], e60, s60)

func _hooks(player: Player, ids: Array, e60: Vector3, s60: Vector3) -> void:
	# Every place on foot from which a hook of the deck is in sight and in reach, a metre apart; and eight of them tried
	var reach: float = player.arsenal.info(&"grapple").reach
	var space := player.get_world_3d().direct_space_state
	for id: String in ids:
		var hook: Node3D = Game.level.get_node("Play/" + id)
		var good: Array = []
		for x in range(-15, 16):
			for z in range(-15, 16):
				for top: float in ([16.0, 7.0] if id.begins_with("HookDeck") else [44.0, 24.0]):
					var at := Vector3(hook.global_position.x + x, top, hook.global_position.z + z)
					var floor_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 9.0, Layers.WORLD))
					if not floor_ or floor_.normal.y < 0.75:
						continue
					var eye: Vector3 = floor_.position + Vector3.UP * 1.62
					if eye.distance_to(hook.global_position) > reach - 0.3:
						continue
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, hook.global_position, Layers.WORLD))
					if not hit or hit.position.distance_to(hook.global_position) < 0.7:
						good.append(floor_.position + Vector3.UP * 0.15)
		print("HOOK %s: reach %.1f m, %d places in sight of it: %s" % [id, reach, good.size(), good.slice(0, 6).map(func(v: Vector3) -> Vector3: return v.snapped(Vector3.ONE * 0.1))])
		var some: Array = []
		for n in mini(8, good.size()):
			some.append(good[n * good.size() / mini(8, good.size())])
		await _hook(player, id, e60 * 24.0 + s60 * 1.0 + Vector3.UP * 17.0 if id.begins_with("HookDeck") else e60 * 38.0 - s60 * 2.0 + Vector3.UP * 36.9, some)

## Stand there, look at the hook, press, and hold forward and jump when it lets go.
func _hook(player: Player, id: String, on: Vector3, starts: Array) -> void:
	for start: Vector3 in starts:
		player.velocity = Vector3.ZERO
		player.global_position = start
		player.reset_physics_interpolation()
		await _wait(0.5)
		var hook: Node3D = Game.level.get_node("Play/" + id)
		var look := hook.global_position - player.view.aim_origin()
		player.view.set_facing(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))
		await _wait(0.2)
		Input.action_press(&"grapple")
		await _wait(0.1)
		Input.action_release(&"grapple")
		var t := 0.0
		var hung := false
		var trail := ""
		var landed := 0.0
		while t < 8.0:
			hung = hung or player.motor.mode == PlayerMotor.Mode.HOOK
			if hung and player.motor.mode != PlayerMotor.Mode.HOOK:
				var over := on - player.global_position
				player.view.set_facing(atan2(-over.x, -over.z), 0.0)
				Input.action_press(&"move_forward")
				# On the ground short of it: a jump now and then, and over the edge
				if player.motor.on_ground or player.is_on_wall():
					landed += 1.0 / 60.0
				if fmod(landed, 0.5) < 0.25:
					Input.action_press(&"jump")
				else:
					Input.action_release(&"jump")
				if landed > 3.0 or player.motor.on_ground and player.global_position.y > on.y - 0.3:
					break
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if int(t * 60.0 + 0.5) % 20 == 0:
				trail += " %s m%d" % [player.global_position.snapped(Vector3.ONE * 0.1), player.motor.mode]
		Input.action_release(&"move_forward")
		Input.action_release(&"jump")
		await _wait(0.5)
		print("HOOK %s from %s, %.1f m off: %s, at %s  %s" % [id, start.snapped(Vector3.ONE * 0.1), look.length(), "UP" if player.global_position.y > on.y - 0.6 else "not up" if hung else "does not catch", player.global_position.snapped(Vector3.ONE * 0.1), trail if hung else ""])

func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
