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
	await _host(arena)
	await _brood(arena)
	await _spent(arena)
	_sounds()
	_tokens(arena)
	_assist()
	_springs()
	_pickups(arena)
	await _eye(arena)
	_register()
	_winch(arena)
	_cues()
	_loadout()
	_save()
	_bindings()
	Game.reached = []
	arena.queue_free()
	return bad

## With nothing left to shoot, a kill by hand gives rivets; with some left it does not.
func _spent(arena: Level) -> void:
	var had := [Game.loadout.loaded.duplicate(), Game.loadout.reserve.duplicate()]
	for left: int in [5, 0]:
		Game.loadout.loaded = {rivet_gun = left}
		Game.loadout.reserve = {}
		var foe: Enemy = arena.spawn(&"skitter", Vector3(6, 0.05, 8), false)
		await get_tree().physics_frame
		foe.take_hit(Hit.make(900, &"blunt", arena.player, foe.global_position, Vector3.FORWARD))
		await get_tree().physics_frame
		var given := arena.find_children("*", "Pickup", true, false).filter(func(p: Pickup) -> bool: return p.dropped and p.kind == &"rivets")
		check(given.size() == (0 if left else 1), "a kill by hand with %d rivets left gave %d pickups" % [left, given.size()])
		for p: Pickup in given:
			p.free()
	Game.loadout.loaded = had[0]
	Game.loadout.reserve = had[1]

func _damage(arena: Level) -> void:
	var host: Enemy = arena.spawn(&"host", Vector3(0, 0.05, 10), false)
	host.dormant = true
	await get_tree().physics_frame
	var start := host.health
	var hit := Hit.make(10, &"rivet", null, host.global_position, Vector3.FORWARD)
	(host.model.part_node(&"body") as Hitbox).take_hit(hit)
	near(start - host.health, 10.0, "body shot")
	start = host.health
	var head := host.model.part_node(&"head") as Hitbox
	check(head != null and host.model.part_node(&"weak") != null, "a host needs a head and a hump to shoot at")
	if head:
		head.take_hit(hit)
		near(start - host.health, 10.0 * head.multiplier, "head shot")
		check(head.multiplier > 1.4, "the head is not a weak point")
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

	var hunter: Enemy = arena.spawn(&"stalker", Vector3(0, 0.05, 10), false)
	hunter.dormant = true
	await get_tree().physics_frame
	for now: int in [Tuning.STORY, Tuning.NIGHTMARE, Tuning.STANDARD]:
		Game.difficulty = now
		near(hunter._memory(), Tuning.value(&"memory", &"stalker"), "how long a stalker remembers at difficulty %d" % now)
	hunter.queue_free()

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
	for id: StringName in [&"host", &"skitter", &"spitter", &"stalker", &"warden", &"foreman", &"brood"]:
		var e: Enemy = arena.spawn(id, Vector3(0, 0.05, 10), false)
		e.set_physics_process(false)
		check(e.model.skeleton != null, "%s has no model of its own" % id)
		for blow in e.attacks:
			check(e.model.has_clip(blow.clip), "%s has no clip for %s" % [id, blow.clip])
		for clip: StringName in e.death_clips + [&"idle", &"alert", &"hit", &"stagger"]:
			check(e.model.has_clip(clip) or e is Boss and clip == &"death_b", "%s has no %s" % [id, clip])
		var soft := e.model.hitboxes.filter(func(b: Hitbox) -> bool: return b.multiplier > 1.4 or e.breakable_parts.has(b.part))
		check(not soft.is_empty(), "%s has nowhere weak" % id)
		e.queue_free()
	for id: StringName in [&"arc_lance", &"grapple"]:
		var held := FpModel.new()
		arena.add_child(held)
		held.setup(id)
		_two_clips(held.player, &"fire", &"fire_hold", id)
		held.queue_free()

## Lies where it is put, gets up before it does anything else, and loses its hook and head whole.
func _host(arena: Level) -> void:
	var host := (load("res://enemies/host.tscn") as PackedScene).instantiate() as Host
	host.dormant = true
	arena.add_child(host)
	host.global_position = Vector3(0, 0.05, 12)
	await get_tree().physics_frame
	check(host.collision_layer == Layers.SLEEPER, "a host lying down is in the way")
	check(host.model.player.current_animation == &"lie", "a host lying down plays %s" % host.model.player.current_animation)
	host.alert(arena.player.global_position, false)
	var from := host.global_position
	for i in 60:
		await get_tree().physics_frame
	check(host.model.player.current_animation == &"spawn" and host.flat_distance(from) < 0.3, "a host walked off before it was up")
	host.set_physics_process(false)
	check(host.collision_layer == Layers.ENEMY, "a host on its feet can be walked through")
	var shot := Hit.make(1, &"rivet", null, host.aim_point(), Vector3.FORWARD)
	host.lose(&"arm_r", shot)
	check(not host.model.skin_mesh("arm_hook").visible and host.model.skin_mesh("body").visible, "the hook stayed on")
	check(not host._allowed(host._swing) and host._allowed(host._slam) and host._slam.near == 0.0, "a host swings a hook it has lost")
	host.model.detach(&"head", Vector3.UP)
	check(not host.model.skin_mesh("head").visible, "the head stayed on")
	host.queue_free()

## Her blows land where they are drawn: in front, under the jaws, along the hook, and no further.
func _brood(arena: Level) -> void:
	var player := arena.player
	player.invulnerable = true
	var brood: Brood = arena.spawn(&"brood", Vector3(0, 0.05, -4), false)
	brood.dormant = true
	brood.set_physics_process(false)
	await get_tree().physics_frame
	for sac in brood._sacs:
		check(brood.model.part_node(sac) != null, "the brood has no %s" % sac)
	for spec: Array in [[brood._bite, 0.0, 5.3, true], [brood._bite, 0.0, 7.4, false], [brood._bite, 30.0, 5.3, false],
			[brood._sweep, 40.0, 5.0, true], [brood._sweep, -20.0, 5.0, true], [brood._sweep, 0.0, 6.8, false], [brood._sweep, -80.0, 4.0, false],
			[brood._slam, 0.0, 4.6, true], [brood._slam, 50.0, 5.0, false]]:
		var a: Attack = spec[0]
		var side := deg_to_rad(spec[1])
		brood.model.play_attack(a.clip, a.windup)
		brood._struck = {brood: true}
		for i in ceili((a.windup + a.active) * 60.0) + 1:
			player.global_position = brood.global_position + Vector3(sin(side), 0, -cos(side)) * float(spec[2])
			brood.model.move(0.0, 1.0 / 60.0)
			await get_tree().physics_frame
			if i >= a.windup * 60.0 and brood._touches(a, player):
				brood._struck[player] = true
		check(brood._struck.has(player) == spec[3], "the brood's %s at %d degrees, %.1f m: %s" % [a.clip, spec[1], spec[2], "missed" if spec[3] else "hit"])
	brood.queue_free()
	player.invulnerable = false

func _sounds() -> void:
	check(Music.stem(&"combat", [&"calm", &"tense", &"combat"]) == &"combat", "combat music")
	check(Music.stem(&"tense", [&"calm", &"combat"]) == &"calm" and Music.stem(&"combat", [&"calm"]) == &"calm", "a theme without a stem goes silent")
	check(Music.stem(&"silence", [&"calm"]) == &"", "silence is not silent")
	for place: StringName in [&"body", &"heart", &"station"]:
		check(Sfx.has(place), "no ambience for %s" % place)
	if Sfx.has(&"garden_note_3"):
		var note := Sfx.play(&"garden_note_3") as AudioStreamPlayer
		near(note.pitch_scale, 1.0, "a tuned sound is out of tune")
		near(Sfx.level(&"garden_note_3"), Sfx.level(&"garden_note"), "one of a set has the level of the set")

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
	var said: Array[String] = []
	var hear := func(text: String, _icon: StringName) -> void: said.append(text)
	Game.toast.connect(hear)
	Pickup._said_full.clear()
	var spare := Pickup.new()
	spare.kind = "injector"
	spare.amount = 1
	arena.add_child(spare)
	for i in 3:
		check(not spare.take(arena.player), "a fourth injector was taken")
		spare._say_full()
	check(said.size() == 1 and said[0] == "Injectors full", "full supplies said %s" % [said])
	Game.toast.disconnect(hear)
	kit.injectors = 0
	var took := [""]
	var note := func(_icon: StringName, text: String) -> void: took[0] = text
	Game.item_taken.connect(note)
	kit.flares = Loadout.MAX_FLARES - 1
	spare.kind = "flare"
	spare.title = "Flare"
	spare.amount = 3
	spare.take(arena.player)
	check(took[0] == "Flare  +1", "taking one flare of three said '%s'" % took[0])
	check(spare.left == 2 and not spare.is_queued_for_deletion(), "two flares of three were not left lying")
	kit.flares = 0
	spare.take(arena.player)
	check(took[0] == "Flare  +2" and spare.is_queued_for_deletion(), "coming back for the rest said '%s'" % took[0])
	var again := Pickup.new()
	again.kind = "rivets"
	arena.add_child(again)
	again.load_state({left = 5})
	kit.reserve.rivets = 0
	again.take(arena.player)
	check(took[0] == "Rivets  +5", "a half-emptied box came back as '%s'" % took[0])
	took[0] = ""
	check(not again.take(arena.player) and took[0] == "" and int(kit.reserve.rivets) == 5, "a used-up box paid out twice: '%s', %s rivets" % [took[0], kit.reserve.rivets])
	Game.item_taken.disconnect(note)

## A stronger winch must pull whatever lives through the hook harder.
func _winch(arena: Level) -> void:
	var pulled: Array[float] = []
	for force: float in [10.0, 14.0]:
		var e: Enemy = arena.spawn(&"skitter", Vector3(0, 0.05, 10), false)
		e.set_physics_process(false)
		e.hooked(Hit.make(8, &"melee", null, e.global_position, Vector3.FORWARD, force))
		check(e.alive, "the hook alone killed it")
		pulled.append(e._knock.length())
		e.queue_free()
	near(pulled[1] / pulled[0], 1.4, "the heavy-duty winch")

func _cues() -> void:
	var captions := Story._captions
	captions._cued.clear()
	captions.cue(&"barrel_fuse", null)
	check(captions._cue.text == "[barrel hisses]", "no words for a burning barrel")
	captions.cue(&"thump_far", null)
	check(captions._cue.text == "[distant thump]", "no words for the thump")
	captions.cue(&"foreman_saw_tell", null)
	captions.cue(&"thump_far", null)
	check(captions._cue.text == "[saw starts]", "the thump was announced twice running")
	for sound: String in Captions.CUES:
		check(Sfx.has(StringName(sound)), "words for a sound that does not exist: %s" % sound)
	for pad: bool in [false, true]:
		Controls.pad_active = pad
		check("{sprint}" in HowTo.text("sprint"), "the sprint hint shows no button")
	Controls.pad_active = false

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
	check(SaveFile.condition == &"backup", "nobody is told that the backup was used")
	file = FileAccess.open(SaveFile.path + ".bak", FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(SaveFile.read().level == "" and SaveFile.condition == &"lost", "two damaged saves look like a first visit")
	SaveFile.erase()
	SaveFile.read()
	check(SaveFile.condition == &"none", "a first visit looks like a lost save")
	SaveFile.path = "user://no_such_folder/save.json"
	var said := [""]
	var hear := func(text: String, _icon: StringName) -> void: said[0] = text
	Game.toast.connect(hear)
	check(not Game.save() and said[0] == Game.SAVE_FAILED, "a failed save was not reported")
	Game.toast.disconnect(hear)
	SaveFile.path = "user://test_rules.json"
	SaveFile.erase()
	SaveFile.path = old
	Game.difficulty = Tuning.STANDARD

## Tall, but never with a head through the ceiling.
func _eye(arena: Level) -> void:
	var player := arena.player
	var motor := player.motor
	var steel := StandardMaterial3D.new()
	arena.solid(Vector3(20, 1, 6), Vector3(100, -0.5, 0), steel)
	for spot: Array in [[94.0, 1.83], [98.0, 1.95], [102.0, 2.1]]:
		arena.solid(Vector3(3, 0.3, 6), Vector3(spot[0], spot[1] + 0.15, 0), steel)
	await get_tree().physics_frame
	player.place(Transform3D(Basis.IDENTITY, Vector3(106, 0.02, 0)))
	for i in 40:
		await get_tree().physics_frame
	near(motor.eye, PlayerMotor.EYE, "eye height in the open")
	for spot: Array in [[94.0, 1.83], [98.0, 1.95], [102.0, 2.1]]:
		player.place(Transform3D(Basis.IDENTITY, Vector3(spot[0], 0.02, 0)))
		if spot[1] > 2.0:
			player.velocity.y = 5.0
		var gap := INF
		for i in 30:
			await get_tree().physics_frame
			gap = minf(gap, spot[1] - player.eye_position().y)
			check(motor.eye > PlayerMotor.EYE_LOW - 0.01, "the eye sank to %.2f under a ceiling at %.2f" % [motor.eye, spot[1]])
		check(gap > 0.1, "the eye came within %.2f m of a ceiling at %.2f" % [gap, spot[1]])
	player.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 3)))

func _register() -> void:
	var was := Game.measured.duplicate(true)
	var knew: Variant = Game.flag(&"revealed")
	Game.measured = {}
	Game.measure(&"skitter")
	check(not HeightRegister.open_to_read(), "the register opened before Mr Lamb had measured anybody")
	Game.measure(&"biscuit")
	Game.measure(&"biscuit")
	Game.measure(&"island")
	check(HeightRegister.open_to_read() and int(Game.measured.biscuit.times) == 2, "the register does not keep its measurements")
	for id: String in Game.measured:
		Game.measured[id]["later"] = true
	Game.set_flag(&"revealed", false)
	check(Game.measured_so_far().is_empty(), "a replay shows later heights")
	Game.set_flag(&"revealed")
	check(Game.measured_so_far().size() == 2, "after the Eye the register shows %s" % [Game.measured_so_far()])
	Game.measure(&"island")
	check("island" in Game.measured_so_far(), "the island was measured and stays hidden")
	for entry: Dictionary in HeightRegister.entries():
		check(entry.name and entry.remark and (entry.heights or entry.id == "island"), "%s is incomplete in the register" % entry.id)
	check(HeightRegister.in_feet(1.98) == "6 ft 6" and HeightRegister.in_feet(1.30) == "4 ft 3", "feet and inches are wrong")
	Game.measured = was
	Game.set_flag(&"revealed", knew)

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
