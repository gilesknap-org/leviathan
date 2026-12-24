extends "res://levels/l1_station/test/walk_stage.gd"
# The steps of a whole playthrough, on level 1's walker. The other ways up need swimming and the grapple: walk_stage.gd tests those.

const ROUTE := [
	["the dip", "go", Vector3(-7.6, -0.6, 37.5), ""],
	["the balcony", "go", Vector3(0, 6, 20), ""],
	["the shore", "go", Vector3(17, 2, 8), ""],
	["shore won", "clear", Vector3(17, 2, 8), "ShoreFight"],
	["the choir", "go", Vector3(36, 3.4, 4), ""],
	["the low way", "go", Vector3(42, 7.6, -21), ""],
	["the loft", "go", Vector3(34.5, 11, -31), ""],
	["the terrace", "go", Vector3(13, 17.8, -30.5), ""],
	["the camp", "go", Vector3(2.4, 17.9, -44), ""],
	["the rib stair's foot", "go", Vector3(-14.5, 17.8, -25), ""],
	["terrace won", "clear", Vector3(-12, 17.8, -27), "TerraceFight"],
	["the ribs", "go", Vector3(-28.6, 24.4, 4), ""],
	["the gallery", "go", Vector3(-8, 33.2, 26), ""],
	["gallery won", "clear", Vector3(2, 33.2, 28), "GalleryFight"],
	["the laboratory", "go", Vector3(17, 33.4, 26.5), ""],
	["her", "go", Vector3(28.8, 33.4, 31.4), ""],
	["the fork", "take", Vector3(30.2, 33.4, 32.6), "Fork"],
	["the wall", "ring", Vector3(27.2, 33.4, 33.4), "Strike"],
	["her cards", "puzzle", Vector3.INF, "Puzzle_cards"],
	["the wall again", "ring", Vector3(27.2, 33.4, 33.4), "Strike"],
	["the passage", "go", Vector3(20.5, 27.6, 58), ""],
	["the lake", "go", Vector3(5, 23.2, 88), ""],
	["the stand", "clear", Vector3(3, 23.2, 90), "Stand"],
]

## Afloat, the way still runs along the bed below: judge it from above.
class Swimmer extends Walker:
	func _way() -> Vector3:
		while _path.size() > 1 and ((_path[0] - player.global_position) * Vector3(1, 0, 1)).length() < 0.9 and absf(_path[0].y - player.global_position.y) < 4.0:
			_path.remove_at(0)
		return super()

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://run_l3.json"
	SaveFile.erase()
	seed(int(opt.seed))
	trace = opt.has("trace")
	Game.level_id = &"l3_cisterns"
	# About what a careful player carries out of the Workings
	var kit := Loadout.new()
	for id: StringName in [&"spanner", &"rivet_gun", &"breacher"]:
		kit.give_weapon(id)
	kit.current = &"rivet_gun"
	kit.loaded = {rivet_gun = 12, breacher = 2}
	kit.reserve = {rivets = 36, shells = 8}
	kit.injectors = 1
	kit.flares = 2
	Game.loadout = kit
	get_tree().change_scene_to_file("res://levels/l3_cisterns/l3_cisterns.tscn")
	for i in 20:
		await get_tree().physics_frame
	_level = Game.level
	_player = _level.player
	_player.invulnerable = opt.has("calm")
	_player.health_changed.connect(_note_health)
	_player.died.connect(func(hit: Hit) -> void:
		dead = true
		_say("DIED at %s to %s" % [_here(), hit.source.name if is_instance_valid(hit.source) else str(hit.kind)]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: _say("fight %s, %s" % [zone.name, _state()]))
		zone.completed.connect(func() -> void: _say("won %s, %s" % [zone.name, _state()]))
	_bot = Swimmer.new()
	_bot.setup(_player, StringName(opt.skill), int(opt.seed))
	add_child(_bot)
	var from := int(opt.from)
	if from > 0:
		await _grant(from)
	for i in range(from, mini(ROUTE.size(), int(opt.to) + 1)):
		var began := clock
		var s: Array = ROUTE[i]
		if s[1] == "ring":
			await _ring(s)
		else:
			await _step(s)
			if s[1] == "clear" and not (_find(s[3]) as EncounterZone).done:
				for e: Enemy in (_find(s[3]) as EncounterZone)._alive:
					_say("   left: %s at %s, state %d" % [e.id, e.global_position.snapped(Vector3.ONE * 0.1), e.state])
		if not dead:
			await _gather()
		if dead:
			print("RUN FAILED: died on the way to '%s' after %.0f s, hurt %d" % [s[0], clock, hurt])
			return
		_say("%-20s %4.0f s, %s" % [s[0], clock - began, _state()])
	var wait := 0.0
	while int(opt.to) >= ROUTE.size() and not _level.finished and wait < 200.0 and not dead:
		await _tick()
		wait += 1.0 / 60.0
	print("RUN %s in %.0f s, hurt %d, stuck %d, revealed %s" % ["COMPLETE" if _level.finished and not stuck else ("finished with help" if _level.finished else "NOT FINISHED"), clock, hurt, stuck, Game.flag(&"revealed")])

func _grant(at: int) -> void:
	for i in at:
		match ROUTE[i][3]:
			"Fork":
				for f: StringName in [&"l3_at_her", &"l3_found"]:
					Game.set_flag(f)
				Story.skip()
				(_find("Fork") as Interactable).use(_player)
			"Puzzle_cards": Game.set_flag(&"puzzle_cards")
	if at > 19:
		(_find("Strike") as Interactable).use(_player)
	for k in range(at - 1, -1, -1):
		if ROUTE[k][2] != Vector3.INF:
			_player.global_position = ROUTE[k][2] + Vector3.UP * 0.3
			break
	for i in 60:
		await get_tree().physics_frame

## Strike the fork, and wait for what the wall does with it.
func _ring(s: Array) -> void:
	await _use(s)
	for i in 240 if not Game.flag(&"puzzle_cards") else 900:
		await _tick()
