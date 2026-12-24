extends Node
# Damage, weak points, limbs, tokens, aim assist, pickups, bindings and tolerant saves.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func near(a: float, b: float, what: String, slack := 0.01) -> void:
	check(absf(a - b) <= slack, "%s: %.3f, expected %.3f" % [what, a, b])

func run() -> Array[String]:
	Game.difficulty = Tuning.STANDARD
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 50}})
	Game.reached = ["x"]
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _damage(arena)
	await _rigs(arena)
	_tokens(arena)
	_assist()
	_springs()
	_pickups(arena)
	_loadout()
	_save()
	_bindings()
	Game.reached = []
	arena.queue_free()
	return bad

func _damage(arena: Level) -> void:
	var host: Enemy = arena.spawn(&"host", Vector3(0, 0.05, 10), false)
	host.dormant = true
	await get_tree().physics_frame
	var start := host.health
	var hit := Hit.make(10, &"rivet", null, host.global_position, Vector3.FORWARD)
	for box in host.model.hitboxes:
		if box.part == &"body":
			box.take_hit(hit)
			break
	near(start - host.health, 10.0, "body shot")
	start = host.health
	var soft := host.model.hitboxes.filter(func(box: Hitbox) -> bool: return box.part in [&"head", &"weak"])
	check(not soft.is_empty(), "the host has no weak point")
	for box: Hitbox in soft.slice(0, 1):
		box.take_hit(hit)
		near(start - host.health, 10.0 * box.multiplier, "head shot")
		check(box.multiplier > 1.4, "the head is not a weak point")
	for i in 3:
		host.take_hit(Hit.make(15, &"pellet", null, host.global_position, Vector3.FORWARD).scaled(0.1, &"arm_l"))
	var arm := Hit.make(40, &"pellet", null, host.global_position, Vector3.FORWARD)
	arm.part = &"arm_l"
	host.health = 500.0
	host.take_hit(arm)
	check(host.lost.has(&"arm_l"), "a shot-up arm stayed on")
	var deaths := [0]
	host.died.connect(func(_e: Enemy) -> void: deaths[0] += 1)
	host.take_hit(Hit.make(9999, &"rivet", null, host.global_position, Vector3.FORWARD))
	host.take_hit(Hit.make(9999, &"rivet", null, host.global_position, Vector3.FORWARD))
	check(deaths[0] == 1 and not host.alive, "death reported %d times" % deaths[0])
	# The player: grace against one-shots, side of the hurt marker.
	var player := arena.player
	player.health = 100.0
	player.take_hit(Hit.make(500, &"melee", null, Vector3.ZERO, Vector3.BACK))
	check(player.alive and player.health <= Tuning.value(&"grace_health") + 0.1, "a single blow killed from full health")
	player.health = 100.0

## The importer renames some bones and clips, so ask the imported models for what we rely on.
func _rigs(arena: Level) -> void:
	for id: StringName in [&"foreman", &"warden"]:
		var e: Enemy = arena.spawn(id, Vector3(0, 0.05, 10), false)
		e.dormant = true
		await get_tree().physics_frame
		for plate: String in e.model.info.get("plates", {}):
			check(e.model.part_node(StringName(plate)) != null, "%s has no hitbox for %s" % [id, plate])
			check(e.model.part_node(StringName(e.model.info.plates[plate])) != null, "%s has nothing under %s" % [id, plate])
		_two_clips(e.model.player, &"charge", &"charge_loop", id)
		e.queue_free()
	for id: StringName in [&"arc_lance", &"grapple"]:
		var held := FpModel.new()
		arena.add_child(held)
		held.setup(id)
		_two_clips(held.player, &"fire", &"fire_loop", id)
		held.queue_free()

func _two_clips(from: AnimationPlayer, once: StringName, loop: StringName, who: StringName) -> void:
	if not from.has_animation(once) or not from.has_animation(loop):
		check(false, "%s lacks %s or %s" % [who, once, loop])
		return
	check(from.get_animation(once).loop_mode == Animation.LOOP_NONE, "%s: %s repeats" % [who, once])
	check(from.get_animation(loop).loop_mode == Animation.LOOP_LINEAR, "%s: %s does not repeat" % [who, loop])

func _tokens(arena: Level) -> void:
	AttackTokens.clear()
	var target := arena.player
	var who: Array[Node] = []
	for i in 4:
		var n := Node.new()
		add_child(n)
		who.append(n)
	var got := 0
	for n in who:
		AttackTokens._last.clear()
		got += int(AttackTokens.request(target, n))
	check(got == 2, "%d melee attackers allowed at once, expected 2" % got)
	AttackTokens.release(who[0])
	AttackTokens._last[target.get_instance_id()] = AttackTokens._now()
	check(not AttackTokens.request(target, who[3]), "no gap between two attacks")
	AttackTokens._last.clear()
	check(AttackTokens.request(target, who[3]), "a freed token was not reusable")
	who[1].free()
	check(AttackTokens.count(target) == 1, "a dead holder kept its token")
	AttackTokens.clear()
	for n in who:
		if is_instance_valid(n):
			n.queue_free()

func _springs() -> void:
	for delta: float in [0.004, 0.016, 0.1, 0.25]:
		var at := [Vector3.ZERO, Vector3(0, 1, 3)]
		for i in ceili(2.0 / delta):
			at = Spring.settle(at[0], at[1], 320.0, 26.0, delta)
		check((at[0] as Vector3).length() < 0.01, "a kick does not settle at %d ms a frame" % (delta * 1000))

func _assist() -> void:
	near(AimAssist.weight(9.0, 2.0, 5.5), 0.0, "no help outside the wide cone")
	near(AimAssist.weight(1.0, 2.0, 5.5), 1.0, "full help inside the narrow cone")
	near(AimAssist.friction(1.0, 1.0), 0.5, "friction on target")
	near(AimAssist.friction(1.0, 0.0), 1.0, "friction at strength 0")
	var side := func(degrees: float) -> Dictionary:
		var foot := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees)) * 10.0
		return AimAssist.nearest(Vector3.ZERO, Vector3.FORWARD, foot + Vector3.DOWN, foot + Vector3.UP, 0.3)
	near(side.call(1.0).error, 0.0, "an aim through the body has no error")
	near(side.call(4.0).error, 4.0 - rad_to_deg(asin(0.03)), "the error is to the edge of the body", 0.05)
	check(side.call(4.0).point.distance_to(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(4.0)) * 10.0) < 0.3, "the shot is not sent inside the outline")
	var spot: Vector3 = side.call(3.0).point
	check(AimAssist.bend(Vector3.ZERO, Vector3.FORWARD, spot, 4.0).angle_to(spot) < 0.001, "a near miss is forgiven")
	near(AimAssist.bend(Vector3.ZERO, Vector3.FORWARD, spot, 0.5).angle_to(Vector3.FORWARD), 0.0, "a wide miss is not")
	Controls.pad_active = false
	near(AimAssist.active_strength(), 0.0, "assist with a mouse")

func _pickups(arena: Level) -> void:
	var kit := Game.loadout
	kit.reserve = {rivets = 55}
	var p := Pickup.new()
	p.kind = "rivets"
	p.amount = 10
	arena.add_child(p)
	p._use(arena.player)
	near(kit.reserve.get(&"rivets", kit.reserve.get("rivets", 0)), 60, "pickup beyond the limit")
	kit.injectors = 3
	near(kit.give(&"injectors", 1, Loadout.MAX_INJECTORS), 0, "a fourth injector")

func _loadout() -> void:
	var kit := Loadout.from_dict({weapons = ["rivet_gun"], amber = 5})
	check(kit.buy(&"rivet_gun", &"bolt", 3) and kit.amber == 2, "could not buy an upgrade")
	check(not kit.buy(&"rivet_gun", &"bolt", 1), "bought the same upgrade twice")
	check(not kit.buy(&"rivet_gun", &"hot", 5), "bought without the amber")
	var again := Loadout.from_dict(JSON.parse_string(JSON.stringify(kit.to_dict())))
	check(again.has_upgrade(&"rivet_gun", &"bolt") and again.has_weapon(&"rivet_gun") and again.amber == 2, "loadout lost in a round trip")

func _save() -> void:
	var old := SaveFile.path
	SaveFile.path = "user://test_rules.json"
	SaveFile.erase()
	check(SaveFile.read().level == "", "a missing save should read as empty")
	var file := FileAccess.open(SaveFile.path, FileAccess.WRITE)
	file.store_string('{"level": "l3_cisterns", "stats": 7, "difficulty": 2.0, "something_new": true}')
	file.close()
	var data := SaveFile.read()
	check(data.level == "l3_cisterns" and data.stats is Dictionary and data.journal is Array, "missing and wrong fields not tolerated")
	Game.restore(data)
	check(Game.difficulty == 2 and Game.stats.has("kills"), "an old save did not restore")
	SaveFile.write(Game.snapshot())
	SaveFile.write(Game.snapshot())
	file = FileAccess.open(SaveFile.path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(SaveFile.read().level == "l3_cisterns", "a damaged save did not fall back to its backup")
	SaveFile.erase()
	SaveFile.path = old
	Game.difficulty = Tuning.STANDARD

func _bindings() -> void:
	for code: Variant in [KEY_Q, "m1", "wu", "b9", "a5+"]:
		var event := Controls.decode(code)
		check(event != null, "cannot decode %s" % code)
		check(Controls.encode(event) == code, "binding %s does not round-trip" % code)
	Settings.bind(&"dash", 0, [KEY_B])
	var event := InputEventKey.new()
	event.physical_keycode = KEY_B
	check(event.is_action(&"dash"), "a rebound key does nothing")
	Settings.reset_bindings()
	check(not event.is_action(&"dash"), "reset left the old binding")
