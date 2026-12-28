extends "res://levels/l1_station/test/walk_stage.gd"
# retry=1: dying goes back to the last save, as it does for a person. resume=1 from=<step>: goes on from the last process's save.
# dry=1: starts without a round.
# The steps of a whole playthrough, on level 1's walker. The other ways up need swimming and the grapple: walk_stage.gd tests those.

const Swimmer := preload("res://levels/l3_cisterns/test/swimmer.gd")
const ROUTE := [
	["the dip", "go", Vector3(-7.6, -0.6, 37.5), ""],
	["the balcony", "go", Vector3(0, 6, 20), ""],
	["the shore", "go", Vector3(17, 2, 8), ""],
	["shore won", "clear", Vector3(17, 2, 8), "ShoreFight"],
	["the choir", "go", Vector3(36, 3.4, 4), ""],
	["the low way", "go", Vector3(42, 7.6, -21), ""],
	["the loft", "go", Vector3(34.5, 11, -31), ""],
	["the terrace", "go", Vector3(14.5, 17.5, -34.4), ""],
	["the camp", "go", Vector3(2.4, 17.9, -44), ""],
	["the rib stair's foot", "go", Vector3(-14.5, 17.8, -25), ""],
	["terrace won", "clear", Vector3(-12, 17.8, -27), "TerraceFight"],
	["the ribs", "go", Vector3(-25.2, 26.5, 12), ""],
	["the gallery", "go", Vector3(-8, 33.2, 26), ""],
	["the laboratory", "go", Vector3(17, 33.4, 26.5), ""],
	["her cards", "puzzle", Vector3.INF, "Puzzle_cards"],
	["her", "veil", Vector3(29.0, 33.4, 32.2), ""],
	["the fork", "take", Vector3(30.2, 33.4, 32.6), "Fork"],
	["the wall", "ring", Vector3(27.2, 33.4, 33.4), "Strike"],
	["the passage", "go", Vector3(20.5, 27.6, 58), ""],
	["the lake", "go", Vector3(5, 23.2, 88), ""],
	["the water", "look", Vector3(3, 23.2, 92), ""],
	["the stand", "clear", Vector3(3, 23.2, 90), "Stand"],
]

## Game seconds without getting nearer the mark, hitting something or finishing a step. Then the run ends where it is.
const PATIENCE := 60.0

var route := ROUTE
var stalled := false
var _swimmer: Swimmer
var _opt := {}
var _saved := 0
var _step_now := 0
var _mark := Vector3.INF
var _title := ""
var _near := INF
var _foes := 0
var _hurt := 0.0
var _idle := 0.0
var _beat := 0.0

func _aim_for(s: Array) -> void:
	_title = s[0]
	_mark = s[2]
	_near = INF
	_idle = 0.0

func _tick() -> void:
	await super()
	if dead or Story.in_cutscene or not is_instance_valid(_player):
		return
	var foes := 0
	var hurt := 0.0
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		foes += 1
		hurt += maxf(e.health, 0.0)
	var gap := _player.global_position.distance_to(_mark) if _mark != Vector3.INF else INF
	_idle += 0.0 if _swimmer.waiting else 1.0 / 60.0
	if gap < _near - 0.5 or foes < _foes or hurt < _hurt - 1.0:
		_near = minf(gap, _near)
		_idle = 0.0
	_foes = foes
	_hurt = hurt
	_beat += 1.0 / 60.0
	if _beat > 15.0:
		_beat = 0.0
		_say("... to '%s', %s" % [_title, _state()])
	if _idle > PATIENCE:
		stalled = true
		dead = true
		print("RUN STALLED at %s going to '%s' after %.0f s, %s" % [_here(), _title, clock, _state()])

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://run_l3%s%s.json" % [opt.get("way", ""), opt.seed]
	seed(int(opt.seed))
	trace = opt.has("trace")
	Game.level_id = &"l3_cisterns"
	Game.difficulty = int(opt.get("hard", "1"))
	# About what a careful player carries out of the Workings
	var kit := Loadout.new()
	for id: StringName in [&"spanner", &"rivet_gun", &"breacher"]:
		kit.give_weapon(id)
	kit.current = &"rivet_gun"
	kit.loaded = {rivet_gun = 12, breacher = 2}
	kit.reserve = {rivets = 36, shells = 8}
	kit.injectors = 1
	kit.flares = 2
	if opt.has("dry"):
		kit.loaded = {rivet_gun = 0, breacher = 0}
		kit.reserve = {}
	Game.loadout = kit
	_opt = opt
	var from := int(opt.from)
	if opt.has("resume"):
		# Goes on from the save of the process before
		await Game.continue_game()
	else:
		SaveFile.erase()
		get_tree().change_scene_to_file("res://levels/l3_cisterns/l3_cisterns.tscn")
	await _enter()
	Game.checkpoint_reached.connect(func() -> void:
		_saved = _step_now
		_say("SAVED at %s, step %d, %s" % [Game.checkpoint_id, _saved, _state()]))
	_saved = from
	if from > 0 and not opt.has("resume"):
		await _grant(from)
	if from == 11 and not opt.has("resume"):
		await _at_the_ribs(float(opt.get("hp", "50")))
	if opt.has("dry") and from == 4:
		# At the choir door with the shore won and nothing left to fire
		for zone: String in ["ShoreFight", "Threads"]:
			(_find(zone) as EncounterZone).load_state(true)
		_player.global_position = Vector3(24.0, 2.6, 5.5)
		_player.health = 60.0
	var i := from
	while i < mini(route.size(), int(opt.to) + 1):
		_step_now = i
		if await _do(route[i]):
			i += 1
			continue
		if stalled or not opt.has("retry"):
			return
		deaths += 1
		_deaths_at[Game.checkpoint_id] = _deaths_at.get(Game.checkpoint_id, 0) + 1
		if _deaths_at[Game.checkpoint_id] > LIVES:
			print("RUN GIVEN UP after %d deaths, %d of them after the save %s" % [deaths, _deaths_at[Game.checkpoint_id], Game.checkpoint_id])
			return
		i = _saved
		await get_tree().create_timer(2.0).timeout
		_bot.queue_free()
		await Game.retry()
		await _enter()
		_say("back at step %d, %s" % [i, _state()])
	if deaths:
		print("RUN DEATHS %d %s" % [deaths, _deaths_at])
	if int(opt.to) < route.size() - 1:
		print("RUN PART %s to %s passed in %.0f s, hurt %d, stuck %d" % [opt.from, opt.to, clock, hurt, stuck])
		fell_short = stuck > 0
		return
	var wait := 0.0
	while int(opt.to) >= route.size() and not _level.finished and wait < 200.0 and not dead:
		await _tick()
		wait += 1.0 / 60.0
	fell_short = stuck > 0 or not _level.finished
	print("RUN %s in %.0f s, hurt %d, stuck %d, revealed %s" % ["COMPLETE" if _level.finished and not stuck else ("finished with help" if _level.finished else "NOT FINISHED"), clock, hurt, stuck, Game.flag(&"revealed")])

## A scene has just been loaded: watch it, and put the bot in charge.
func _enter() -> void:
	for i in 20:
		await get_tree().physics_frame
	_level = Game.level
	_player = _level.player
	_player.invulnerable = _opt.has("calm")
	_last = _player.health
	dead = false
	_player.health_changed.connect(_note_health)
	_player.died.connect(func(hit: Hit) -> void:
		dead = true
		_say("DIED at %s to %s" % [_here(), (hit.source.get("id") if hit.source is Enemy else hit.source.name) if is_instance_valid(hit.source) else str(hit.kind)]))
	if not Story.cutscene_started.is_connected(_note_scene):
		Story.cutscene_started.connect(_note_scene)
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: _say("fight %s, %s" % [zone.name, _state()]))
		zone.completed.connect(func() -> void: _say("won %s, %s" % [zone.name, _state()]))
	_swimmer = Swimmer.new()
	_bot = _swimmer
	_bot.setup(_player, StringName(_opt.skill), int(_opt.seed) + deaths)
	_swimmer.bold = _opt.has("bold")
	add_child(_bot)

func _note_scene(id: StringName) -> void:
	_say("cutscene %s" % id)

## One step of the route. False if it ended the run or the player.
func _do(s: Array) -> bool:
	var began := clock
	_aim_for(s)
	if s[1] == "ring":
		await _ring(s)
	elif s[1] == "veil":
		for k in 360:
			await _tick()
		await _walk(s[2], s[0])
	elif s[1] == "look":
		await _look_out(s[2], s[0])
	else:
		await _step(s)
		if s[1] == "clear" and not (_find(s[3]) as EncounterZone).done:
			for e: Enemy in (_find(s[3]) as EncounterZone)._alive:
				_say("   left: %s at %s, state %d" % [e.id, e.global_position.snapped(Vector3.ONE * 0.1), e.state])
	if not dead:
		await _gather()
	if dead:
		if not stalled:
			print("RUN FAILED: died on the way to '%s' after %.0f s, hurt %d" % [s[0], clock, hurt])
		return false
	_say("%-20s %4.0f s, %s" % [s[0], clock - began, _state()])
	return true

## To the edge of the water, and look out over it, as whoever comes there does. Until then the end does not begin.
func _look_out(at: Vector3, title: String) -> void:
	await _walk(at, title, 1.2)
	_bot.goal = Vector3.INF
	_hands(false)
	var time := 0.0
	while time < 6.0 and not dead and not Game.flag(&"l3_lake"):
		_look(_player.view.aim_origin() + Vector3(0, 0, 30))
		await _tick()
		time += 1.0 / 60.0
	_hands(true)

func _grant(at: int) -> void:
	for i in at:
		match route[i][3]:
			"Fork":
				for f: StringName in [&"l3_at_her", &"l3_found"]:
					Game.set_flag(f)
				Story.skip()
				(_find("Fork") as Interactable).use(_player)
			"Puzzle_cards": Game.set_flag(&"puzzle_cards")
			"Strike": (_find("Strike") as Interactable).use(_player)
	for k in range(at - 1, -1, -1):
		if route[k][2] != Vector3.INF:
			_player.global_position = route[k][2] + Vector3.UP * 0.3
			break
	for i in 60:
		await get_tree().physics_frame

## As one comes to the rib stair's save: the terrace is won, and it has cost something.
func _at_the_ribs(health: float) -> void:
	(_find("TerraceFight") as EncounterZone).load_state(true)
	_player.global_position = Vector3(-18.0, 18.6, -22.4)
	_player.health = health
	for i in 30:
		await _tick()
	await _gather()
	_say("at the ribs with %s" % _state())

func _busy() -> bool:
	return super() or _swimmer.waiting

## Strike the fork, and wait for what the wall does with it.
func _ring(s: Array) -> void:
	await _use(s)
	for i in 900:
		await _tick()
