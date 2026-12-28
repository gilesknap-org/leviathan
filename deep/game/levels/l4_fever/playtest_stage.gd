extends Node
# The tests behind playtest.gd. Each puts the player somewhere, holds keys like a person would and says how it went.

const SCENE := "res://levels/l4_fever/l4_fever.tscn"
var level: Level
var p: Player
var keys := {}
var options := {}

func run(names: PackedStringArray) -> void:
	Settings.volatile = true
	SaveFile.path = "user://l4_playtest_%d.json" % OS.get_process_id()
	for word in names:
		if word.contains("="):
			options[word.get_slice("=", 0)] = word.get_slice("=", 1)
	for id in names:
		if id.contains("="):
			continue
		SaveFile.erase()
		Game.flags = {}
		Game.checkpoint_id = ""
		Game.level_states = {}
		Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], loaded = {rivet_gun = 12, breacher = 2, arc_lance = 100}, reserve = {rivets = 60, shells = 16}, injectors = 3, flares = 4})
		if options.has("lean"):                  # about what somebody has left who comes down from Topside
			Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], loaded = {rivet_gun = 12, breacher = 2, arc_lance = 100}, reserve = {rivets = 24, shells = 4}, injectors = 1, flares = 2})
		level = load(SCENE).instantiate()
		if options.has("retry"):                 # the game itself puts the next one in its place
			get_tree().root.add_child(level)
			get_tree().current_scene = level
		else:
			add_child(level)
		for i in 6:
			await get_tree().physics_frame
		p = level.player
		p.invulnerable = true
		print("== ", id)
		await call(id)
		release()
		level.queue_free()
		await get_tree().process_frame

## hands=1: nothing is done for the player. What the other walks help with ends this one: the level has a block there, or this test does.
func _help(what: String) -> void:
	if not options.has("hands"):
		return
	print("BLOCK  %5.0f s %s; at %s, looking at %s; %s; %s" % [clock, what, p.global_position.snapped(Vector3.ONE * 0.1), p.interact.target, _load(), _who()])
	print("WALK   %.0f s, BLOCKED" % clock)
	release()
	get_tree().quit(1)
	await get_tree().create_timer(1e6).timeout

## Turn towards a point as a hand on the mouse does. True once it is under the eye.
func _turn_to(at: Vector3, close := 0.02) -> bool:
	var d := at - p.view.aim_origin()
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	if not options.has("hands"):
		p.view.set_facing(yaw, pitch)
		return true
	var off := Vector2(wrapf(yaw - p.view.yaw, -PI, PI), pitch - p.view.pitch)
	bot._turn((Vector2(-off.x, -off.y) * 0.35).limit_length(0.12))
	return off.length() < close

func put(at: Vector3, yaw := 0.0) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.view.set_facing(deg_to_rad(yaw), 0.0)
	p.reset_physics_interpolation()

func look(to: Vector3) -> void:
	if options.has("hands"):
		_turn_to(Vector3(to.x, p.view.aim_origin().y, to.z))
		return
	var d := to - p.global_position
	p.view.set_facing(atan2(-d.x, -d.z), 0.0)

func key(id: String, on: bool) -> void:
	if keys.get(id, false) == on:
		return
	keys[id] = on
	var e := InputEventKey.new()
	e.physical_keycode = Bot.KEYS[id]
	e.keycode = Bot.KEYS[id]
	e.pressed = on
	Input.parse_input_event(e)

func tap(id: String) -> void:
	key(id, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	key(id, false)

func release() -> void:
	for id: String in keys.keys():
		key(id, false)

func step(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame

func say(what: String) -> void:
	print("%6.1f s  %s  at (%.1f, %.1f, %.1f)" % [WorldFx.current.time, what, p.global_position.x, p.global_position.y, p.global_position.z])

## Ride the updraught from the edge of the pit; where does it put you?
func updraught() -> void:
	for way: Array in [["south", 180.0], ["west", 270.0], ["east", 90.0], ["north", 0.0]]:
		WorldFx.current.time = 24.0        # the breath in has begun
		put(Vector3(0, -13.8, 0), -way[1])
		await step(20)
		var top := -99.0
		await tap("jump")
		for i in 60 * 14:
			await step()
			if i % 30 == 0 and p.motor.on_ground and p.global_position.y < -10:
				tap("jump")
			top = maxf(top, p.global_position.y)
			if p.global_position.y > 12.0:
				key("forward", true)
			if p.motor.on_ground and p.global_position.y > -5.0:
				break
		release()
		say("updraught %s: top %.1f, landed %s" % [way[0], top, p.motor.on_ground])
		await step(5)

## Sprint jump each gallery gap with the wind, then in still air.
func gaps() -> void:
	for t: Array in [["with the wind", 1.0], ["still", 6.75], ["against", 13.5]]:
		for gap: Array in [["S to W", 236.0, 257.0], ["W to N", 316.0, 337.0], ["N to E", 38.0, 58.0], ["E to S", 102.0, 150.0]]:
			WorldFx.current.time = t[1]
			var a := deg_to_rad(gap[1] - 13.0)
			var r := 27.6
			put(Vector3(sin(a) * r, 9.8, -cos(a) * r))
			await step(3)
			key("sprint", true)
			key("forward", true)
			var jumped := false
			var done := ""
			for i in 60 * 5:
				var now := rad_to_deg(atan2(p.global_position.x, -p.global_position.z))
				now = fposmod(now, 360.0)
				var next := deg_to_rad(now + (10.0 if not jumped else 14.0))
				look(Vector3(sin(next) * r, 0, -cos(next) * r))
				var from: float = fposmod(gap[1], 360.0)
				if not jumped and now > from - 1.2 and now < from + 6.0:
					jumped = true
					tap("jump")
				await step()
				if p.global_position.y < 7.5:
					done = "fell %.0f degrees short" % fposmod(gap[2] - now, 360.0)
					break
				if jumped and i > 20 and now > fposmod(gap[2], 360.0) and p.motor.on_ground and p.global_position.y > 9.0:
					done = "landed"
					break
			release()
			print("   %-14s %-7s %s" % [t[0], gap[0], done if done else "neither"])

## Ride a clot from the dock, leaning left or right at the forks.
func ride() -> void:
	var canal: FeverCanal = level.find_child("Canal", true, false)
	canal.entered.connect(func(b: String) -> void: say("into " + b))
	for lean: float in [-1.0, 1.0]:
		var c := canal.rafts[0] if lean < 0 else canal.rafts[1]
		c.branch = "spring"; c.orbit = -1.0; c.along = canal.dock_at; c._here = c._goal(); c.position = c._here
		await step(4)
		put(c.global_position + Vector3(0, 0.6, 0))
		await step(30)
		say("aboard: %s" % c.riding())
		var worst := 0.0
		for i in 60 * 90:
			var right := canal.at(c.branch, c.along)[1].cross(Vector3.UP) if c.orbit < 0.0 else Vector3.RIGHT
			var want := c.global_position + right * lean * 0.8
			var off := (want - p.global_position) * Vector3(1, 0, 1)
			look(want)
			key("forward", off.length() > 0.4)
			await step()
			worst = maxf(worst, ((p.global_position - c.global_position) * Vector3(1, 0, 1)).length())
			if p.global_position.y < c.global_position.y - 0.3:
				say("fell in (%s %.0f)" % [c.branch, c.along])
				break
			if c.orbit >= 0.0:
				say("in the basin after %.0f s, furthest from the middle %.1f m" % [i / 60.0, worst])
				break
		release()

# ---- the whole level -----------------------------------------------------

## name, where to go, then what to do there: a flag to wait for, "node X" (feeders, then burn), "ride", or nothing.
const PETAL := Vector3(-74.8, 17.3, 3.1)
const BEYOND := Vector3(-72.4, 19.4, 9.0)
const ROUTE := [
	["rope", Vector3(-13, 13.5, 121), "leap"],
	["court", Vector3(0, 9.5, 74), "warden_truce"],
	["balcony", Vector3(0, 9.5, 27), "l4_hub"],
	["hall floor", Vector3(6, 0, 12), ""],
	["relay", Vector3(35, 0, 20), ""],
	["garden floor", Vector3(-60, -1, 6), ""],
	["garden shelf", Vector3(-50, 10.5, 2), ""],
	["third petal", PETAL, ""],
	["garden gap", BEYOND, "leap"],
	["garden top", Vector3(-59, 26, 16.8), "node GardenNode"],
	["slide", Vector3(-19, 9.6, 21), ""],
	["dock", Vector3(49, -2.9, 9), "ride"],
	["basin", Vector3(20.5, -5.2, -62), "node CanalNode"],
	["hall again", Vector3(18, 0, -18), ""],
	["nursery", Vector3(-30, -15, -58), ""],
	["nerve", Vector3(-41, -14.2, -87.6), "puzzle"],
	["hold", Vector3(12, 0, 13), "l4_gate"],
	["wound", Vector3(4, 0, -56), "l4_bore"],
	["bore 1", Vector3(6.5, -1.2, -94), ""],
	["bore 2", Vector3(-3, -3.8, -145), ""],
	["bore 3", Vector3(-4, -7, -212), ""],
	["tear", Vector3(3.5, -6.8, -228.4), ""],
	["end", Vector3(21, -6.5, -234.5), "finished"],
]

## The test bot, but it may take the drops that have no way back (navigation layer 4), and its paths do not give up on a big mesh.
class Walker extends Bot:
	## On the vein ride: what to stay on, or where to wade to.
	var raft: Node3D
	var wade := Vector3.INF
	## Something worth picking up: it comes before the goal and before keeping away from things.
	var fetch := Vector3.INF
	var _hop := 0.0
	## The way to what it fetches. The eyes ask for the way to the goal in the same frame, and with one path for both it turned to and fro on the spot.
	var _fetch_path := PackedVector3Array()
	var _fetch_wait := 0.0

	func _move(delta: float) -> void:
		if not is_instance_valid(raft) and wade == Vector3.INF:
			# Something it knows of but cannot see is no reason to walk into a wall towards it: keep to the way
			var was := _target
			var to := goal
			var fetches := fetch != Vector3.INF
			if fetches:
				_target = null
				goal = fetch
				_swap_paths()
			elif is_instance_valid(_target) and not _known.get(_target, {}).get("clear", false):
				_target = null
			super(delta)
			if fetches:
				_swap_paths()
			_target = was
			goal = to
			return
		var off := ((raft.global_position if is_instance_valid(raft) else wade) - player.global_position) * Vector3(1, 0, 1)
		var local := Basis(Vector3.UP, player.view.yaw).inverse() * (off.normalized() if off.length() > 0.5 else Vector3.ZERO)
		_key("forward", local.z < -0.3)
		_key("back", local.z > 0.3)
		_key("left", local.x < -0.3)
		_key("right", local.x > 0.3)
		_key("sprint", local.z < -0.5 and off.length() > 2.5)
		_hop -= delta
		if is_instance_valid(raft) and off.length() > 1.0 and off.length() < 5.5 and _hop <= 0.0:
			_hop = 0.8
			tap("jump")

	func _swap_paths() -> void:
		var path := _path
		var wait := _path_wait
		_path = _fetch_path
		_path_wait = _fetch_wait
		_fetch_path = path
		_fetch_wait = wait

	func _way() -> Vector3:
		if is_instance_valid(raft) or wade != Vector3.INF:
			return ((raft.global_position if is_instance_valid(raft) else wade) - player.global_position) * Vector3(1, 0, 1)
		_path_wait -= get_physics_process_delta_time()
		if _path_wait <= 0.0:
			_path_wait = 0.4
			var query := NavigationPathQueryParameters3D.new()
			query.map = player.get_world_3d().navigation_map
			query.start_position = player.global_position
			query.target_position = goal
			query.path_search_max_polygons = 0
			query.navigation_layers = 5
			var result := NavigationPathQueryResult3D.new()
			NavigationServer3D.query_path(query, result)
			_path = result.path
		while _path.size() > 1 and ((_path[0] - player.global_position) * Vector3(1, 0, 1)).length() < 0.6 and absf(_path[0].y - player.global_position.y) < 1.6:
			_path.remove_at(0)
		return ((_path[0] - player.global_position) * Vector3(1, 0, 1)).normalized() if _path else Vector3.ZERO

var bot: Walker
var clock := 0.0
var hurt := 0.0
var last := 100.0
var moved := 0
var _deaths_at := {}
## Of walk alone, which playtest.gd ends with; the other parts say themselves what they found.
var fell_short := false

func walk() -> void:
	_take_charge()
	if options.has("lean"):
		_watch_supplies()
	var first := int(options.get("from", 0))
	# Starting part-way: what is behind is won, and the two wardens have come along
	for id: String in {Welcome = 4, GardenFight = 10, GardenRage = 10, Rapids = 13, ValveRoom = 13, FineVessel = 13, BasinFight = 13, CanalRage = 13}:
		if first >= {Welcome = 4, GardenFight = 10, GardenRage = 10, Rapids = 13, ValveRoom = 13, FineVessel = 13, BasinFight = 13, CanalRage = 13}[id]:
			(level.find_child(id, true, false) as EncounterZone).done = true
	var i := -1
	if options.has("at"):
		i = await _poorly_at(options.at) - 1
		first = 0
	while i + 1 < ROUTE.size():
		i += 1
		var r: Array = ROUTE[i]
		if i < first:
			_grant(r)
			continue
		if i == first and i:
			put(ROUTE[i - 1][1] + Vector3.UP * 0.3)
			await step(10)
			if first > 1:
				await (level as Node)._kin()
		if r[2] == "leap":
			await _leap(r[1], r[0])
		else:
			await _go(r[0], r[1], 140.0)
			await _do(r)
		if not p.alive:
			deaths += 1
			var save := Game.checkpoint_id
			_deaths_at[save] = _deaths_at.get(save, 0) + 1
			# deaths=: so many in all; without it, seven after one save
			if not options.has("retry") or options.has("deaths") and deaths >= int(options.deaths) or _deaths_at[save] > 6:
				print("WALK   ended by deaths: %s" % _deaths_at)
				break
			i = await _again_from() - 1
			first = 0
			continue
		print("STEP   %5.0f s %s, wardens %d" % [clock, r[0], (level as Node).escort.living().size()])
		if i == int(options.get("to", 99)):
			break
	fell_short = moved > 0 or not p.alive or not options.has("to") and not level.finished
	print("WALK   %.0f s, hurt %d, deaths %d, moved by hand %d times, finished %s, secrets %s" % [clock, hurt, deaths, moved, level.finished, level.secrets()])
	bot.queue_free()

func _take_charge() -> void:
	p.invulnerable = not options.has("mortal")
	last = p.health
	p.health_changed.connect(func(v: float) -> void: hurt += maxf(last - v, 0.0); last = v)
	p.died.connect(func(hit: Hit) -> void: print("DIED   %5.0f s at %s by %s; %s; running: %s" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), (hit.source.get("id") if hit.source is Enemy else hit.source.name) if is_instance_valid(hit.source) else hit.kind, _load(), _who()]))
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: print("       %5.0f s fight %s" % [clock, zone.name]); _supply())
		zone.completed.connect(func() -> void: print("       %5.0f s won %s, hurt so far %d, %s; of the last few one was idle for %.0f s, one out of sight for %.0f s" % [clock, zone.name, hurt, _load(), _worst(zone, 2), _worst(zone, 3)]))
	bot = Walker.new()
	bot.setup(p, StringName(options.get("skill", "competent")), int(options.get("seed", 1)) + deaths)
	add_child(bot)
	if options.has("hands") and not get_tree().physics_frame.is_connected(_watch):
		get_tree().physics_frame.connect(_watch)

## at=GardenDoor hp=10 rivets=3 shells=0 injectors=0: somebody reaches that save in this state, dies later and tries again from it.
func _poorly_at(id: String) -> int:
	var here: int = PICK_UP[id]
	for i in here:
		_grant(ROUTE[i])
	for z: String in WON_BEFORE:
		if here >= WON_BEFORE[z]:
			(level.find_child(z, true, false) as EncounterZone).done = true
	await step(30)
	p.invulnerable = true
	p.health = float(options.get("hp", "10"))
	Game.loadout.loaded[&"rivet_gun"] = int(options.get("rivets", "3"))
	Game.loadout.loaded[&"breacher"] = 0
	Game.loadout.reserve["rivets"] = 0
	Game.loadout.reserve["shells"] = int(options.get("shells", "0"))
	Game.loadout.injectors = int(options.get("injectors", "0"))
	(level.find_children(id, "Checkpoint", true, false)[0] as Checkpoint).activate()
	return await _again_from()

const WON_BEFORE := {Welcome = 5, GardenFight = 11, GardenRage = 11, Rapids = 13, ValveRoom = 13, FineVessel = 13, BasinFight = 13, CanalRage = 13, Hold = 17, Bore1 = 18, Bore2 = 19}

## Where each save takes the walk up again.
const PICK_UP := {AfterTruce = 2, HallFloor = 3, RelaySave = 5, GardenDoor = 5, DockSave = 11, BasinSave = 12, NurseryDoor = 14, NerveSave = 15, Solved = 16, BoreMouth = 17, BoreSave = 18, BoreSave2 = 19}
var deaths := 0
var _was := Vector3.INF

## "Try again" on the death screen.
func _again_from() -> int:
	bot.queue_free()
	release()
	_want = null
	_spurned.clear()
	_begun.clear()
	await get_tree().create_timer(1.0).timeout
	await Game.retry()
	level = Game.level
	await step(6)
	p = level.player
	_take_charge()
	if options.has("lean"):
		_look_about()
	var here := Game.checkpoint_id.get_file()
	var next: int = PICK_UP.get(here, 0)
	while ROUTE[next][2].begins_with("node ") and Game.flag((level.find_child(ROUTE[next][2].substr(5), true, false) as FeverNode).flag):
		next += 1
	print("BACK   %5.0f s, death %d, at %s with %s; on to %s" % [clock, deaths, here if here else "the start", _load(), ROUTE[next][0]])
	return next

## Every climb on to a ledge, and every one the motor refuses because there is a ceiling below the ledge.
var _climbing := false
var _no_climb := -9.0
func _climbs() -> void:
	var m := p.motor
	if (m.mode == m.Mode.MANTLE) != _climbing:
		_climbing = not _climbing
		if _climbing:
			print("CLIMB  %5.0f s from %s to %s" % [clock, m._mantle_from.snapped(Vector3.ONE * 0.1), m._mantle_to.snapped(Vector3.ONE * 0.1)])
	var wish: Vector3 = m._wish()
	if clock - _no_climb < 1.0 or wish.length() < 0.3 or not (m.held(&"jump") or m._buffer > 0.0) or m._find_ledge(wish.normalized()) != Vector3.INF:
		return
	var dir := wish.normalized()
	var space := p.get_world_3d().direct_space_state
	var feet := p.global_position
	var wall := {}
	for y: float in [0.55, 1.1, 1.6]:
		wall = space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * y, feet + Vector3.UP * y + dir * (m.RADIUS + m.MANTLE_REACH), Layers.WORLD))
		if wall:
			break
	if not wall or absf(wall.normal.y) > 0.35:
		return
	var over: Vector3 = wall.position + dir * 0.28
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, feet.y + m.MANTLE_MAX + 0.1, over.z), Vector3(over.x, feet.y + 0.45, over.z), Layers.WORLD))
	if not hit or hit.normal.y < 0.7:
		return
	var ledge: Vector3 = hit.position + Vector3.UP * 0.02
	if m._fits(ledge, m.CROUCH_HEIGHT) and m._fits(Vector3(feet.x, ledge.y, feet.z), m.CROUCH_HEIGHT):
		_no_climb = clock
		print("REFUSED %4.0f s climb from %s to %s, on %s" % [clock, feet.snapped(Vector3.ONE * 0.1), ledge.snapped(Vector3.ONE * 0.1), hit.collider.name])

## The bot has no eye for pickups off its path; it gets what a player would have found by now.
func _supply() -> void:
	if options.has("lean"):
		return
	Game.loadout.reserve["rivets"] = maxi(Game.loadout.reserve.get("rivets", 0), 36)
	Game.loadout.reserve["shells"] = maxi(Game.loadout.reserve.get("shells", 0), 8)

func _tick() -> void:
	await get_tree().physics_frame
	clock += 1.0 / Engine.physics_ticks_per_second
	if options.has("lean") and p.alive:
		_scavenge()
	if Engine.get_physics_frames() % 15 == 0:
		_time_the_last()

## The last few of a fight, once nobody else is coming: enemy -> [seconds idle, seconds out of sight now, the longest of each]
var _last := {}

func _time_the_last() -> void:
	for zone: EncounterZone in get_tree().get_nodes_in_group(&"encounter"):
		if not zone.running or zone._waiting or zone._pending > 0 or zone.remaining() > 3 or zone.wave + 1 < zone.waves.size():
			continue
		for e: Enemy in zone._alive:
			var its: Array = _last.get_or_add("%s/%s" % [zone.name, e.name], [0.0, 0.0, 0.0, 0.0])
			its[0] = 0.0 if e.is_hunting() else its[0] + 0.25
			its[1] = 0.0 if zone._in_play(e) else its[1] + 0.25
			its[2] = maxf(its[2], its[0])
			its[3] = maxf(its[3], its[1])
			if its[1] > 0.0 and fmod(its[1], 8.0) == 0.0:
				print("       %5.0f s %s/%s out of sight for %.0f s, %.0f m off at %s" % [clock, zone.name, e.name, its[1], e.global_position.distance_to(p.global_position), e.global_position.snapped(Vector3.ONE * 0.1)])

func _worst(zone: EncounterZone, what: int) -> float:
	var out := 0.0
	for who: String in _last:
		if who.begins_with(zone.name + "/"):
			out = maxf(out, _last[who][what])
	return out

## Every frame, whatever the test is at.
func _watch() -> void:
	if is_instance_valid(p) and p.is_inside_tree():
		if _was != Vector3.INF and p.global_position.distance_to(_was) > 1.5:
			print("CARRIED %4.0f s %.1f m in one step to %s, %s" % [clock, p.global_position.distance_to(_was), p.global_position.snapped(Vector3.ONE * 0.1), "in a scene" if Story.in_cutscene else "by the level"])
		_was = p.global_position
		_climbs()

# lean=1: no help with ammunition. It starts with a modest load and picks up what lies near its way.
const NEAR := 12.0        # metres to walk for it
const FAR := 30.0         # the same with next to no rivets and nobody about
const SHELL := 5          # rivets' worth
var _things: Array = []
var _spurned := {}
var _want: Pickup
var _want_for := 0.0
var _had := 0
var _gained := 0
var _dry := false
var _begun := {}

func _rivets() -> int:
	return p.arsenal.loaded(&"rivet_gun") + int(Game.loadout.reserve.get("rivets", 0))

func _shells() -> int:
	return p.arsenal.loaded(&"breacher") + int(Game.loadout.reserve.get("shells", 0))

func _worth() -> int:
	return _rivets() + _shells() * SHELL

## Few enough that a player looks round for more in the middle of a fight. Shells do not make up for rivets at a distance.
func _short() -> bool:
	return _worth() <= 45 or _rivets() < 12

func _lying() -> int:
	var sum := 0
	for t: Variant in _things:
		if is_instance_valid(t) and not t.is_queued_for_deletion() and t.visible and t.kind in ["rivets", "shells"] and t.global_position.distance_to(p.global_position) < 30.0:
			sum += t.amount * (SHELL if t.kind == "shells" else 1)
	return sum

func _load() -> String:
	return "health %d, rivets %d, shells %d, injectors %d" % [p.health, _rivets(), _shells(), Game.loadout.injectors]

func _watch_supplies() -> void:
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Pickup:
			_things.append(n))
	print("AMMO      0 s start: ", _load())
	Game.checkpoint_reached.connect(func() -> void: print("AMMO   %5.0f s save %s: %s" % [clock, Game.checkpoint_id.get_file(), _load()]))
	_look_about()

func _look_about() -> void:
	_things.assign(level.find_children("*", "Pickup", true, false))
	_had = _worth()
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void:
			_begun[zone.name] = [_worth(), _gained]
			print("AMMO   %5.0f s before %s: %s" % [clock, zone.name, _load()]))
		zone.completed.connect(func() -> void:
			var was: Array = _begun.get(zone.name, [_worth(), _gained])
			var had: int = was[0] + _gained - was[1]
			print("AMMO   %5.0f s after %s: %s; %d%% of %d left, %d more lying about" % [clock, zone.name, _load(), 100 * _worth() / maxi(had, 1), had, _lying()]))

func _scavenge() -> void:
	var now := _worth()
	_gained += maxi(now - _had, 0)
	_had = now
	if (now == 0) != _dry:
		_dry = now == 0
		print("DRY    %5.0f s at %s, %s" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), "nothing left" if _dry else "found some: " + _load()])
	if is_instance_valid(_want) and not _want.is_queued_for_deletion() and bot.active and not is_instance_valid(bot.raft) and bot.wade == Vector3.INF:
		_want_for += 1.0 / Engine.physics_ticks_per_second
		if options.has("steps") and fmod(_want_for, 1.0) < 0.017:
			print("       %5.0f s after %s at %s, from %s, next %s" % [clock, _want.name, _want.global_position.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1), bot._path[0].snapped(Vector3.ONE * 0.1) if bot._path else "none"])
		if _want_for > (12.0 if _rivets() < 12 else 6.0):
			print("       %5.0f s gave up on %s, %.1f m off, from %s" % [clock, _want.name, _want.global_position.distance_to(p.global_position), p.global_position.snapped(Vector3.ONE * 0.1)])
			_spurned[_want] = clock
			_want = null
	else:
		_want = null
	if _want or not bot.active or is_instance_valid(bot.raft) or bot.wade != Vector3.INF or Engine.get_physics_frames() % 20 or Story.in_cutscene or (_hunted() and not _short()):
		bot.fetch = _want.global_position if _want else Vector3.INF
		return
	var least := FAR if _rivets() < 12 and not _hunted() else NEAR
	_things = _things.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.is_queued_for_deletion() and (t.visible or t.name.begins_with("Siege")))
	var look := _rivets() < 12 and not _hunted() and Engine.get_physics_frames() % 300 == 0
	for t: Pickup in _things:
		var to: Vector3 = t.global_position
		if not t.visible or clock - _spurned.get(t, -99.0) < 25.0 or to.distance_to(p.global_position) > least or not _useful(t.kind):
			continue
		var way := NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, to, true, 5)
		if look:
			print("       %5.0f s empty at %s: %s %.1f m off, way ends %s short" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), t.name, to.distance_to(p.global_position), "-" if way.is_empty() else str(snappedf(way[-1].distance_to(to), 0.1))])
		if way.is_empty() or way[-1].distance_to(to) > 1.1:
			continue
		var far := p.global_position.distance_to(way[0])
		for i in way.size() - 1:
			far += way[i].distance_to(way[i + 1])
		if far < least:
			least = far
			_want = t
	_want_for = 0.0
	bot.fetch = _want.global_position if _want else Vector3.INF

func _useful(kind: String) -> bool:
	match kind:
		"rivets", "shells":
			return Game.loadout.reserve.get(kind, 0) < Loadout.MAX_RESERVE[kind] - 2
		"injector":
			return Game.loadout.injectors < Loadout.MAX_INJECTORS
	return false

func _grant(r: Array) -> void:
	if r[2].begins_with("node "):
		(level.find_child(r[2].substr(5), true, false) as FeverNode).burn()
	elif r[2] == "puzzle":
		Game.set_flag(&"puzzle_rhythm")
	elif r[2] and r[2] not in ["ride", "finished", "leap"]:
		Game.set_flag(StringName(r[2]))

## Up in the gardens there is a gap that only a jump crosses. After a fall it has to be crossed again.
func _again(to: Vector3) -> void:
	if to.x < -45.0 and to.y > 18.3 and p.global_position.y < 17.0 and p.alive:
		await _go("third petal", PETAL, 75.0)
		await _leap(BEYOND, "garden gap")

func _hunted() -> bool:
	return get_tree().get_nodes_in_group(&"enemy").any(func(e: Enemy) -> bool: return e.alive and e.is_hunting() and e.hostile_to_player())

func _go(id: String, to: Vector3, limit: float) -> void:
	if id != "third petal":
		await _again(to)
	bot.active = true
	bot.goal = to
	var here := p.global_position
	var stuck := 0.0
	var time := 0.0
	var tries := 0
	while p.alive and not level.finished:
		await _tick()
		var delta := 1.0 / Engine.physics_ticks_per_second
		if Story.in_cutscene:
			continue
		time += delta * (0.35 if Game.in_combat() and _hunted() else 1.0)       # a fight takes the time it takes
		if id != "third petal" and to.x < -45.0 and to.y > 18.3 and p.global_position.y < 17.0 and p.motor.on_ground and not Game.in_combat():
			print("       %5.0f s fell off the petals, up again" % clock)
			await _go(id, to, limit)
			return
		var left := p.global_position.distance_to(to)
		if left < 2.4 and time > limit:
			print("       %5.0f s waited in vain: %s" % [clock, _who()])
		if left < 2.4 and (not Game.in_combat() or time > limit):
			return
		# Stuck is standing still: a spiral stair leads away from its top half the time
		if p.global_position.distance_to(here) > 1.2 or Game.in_combat():
			here = p.global_position
			stuck = 0.0
		stuck += delta
		if options.has("trace") and stuck > 1.5 and fmod(stuck, 1.0) < delta:
			print("       %5.0f s held up at %s, next %s" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), bot._path[0].snapped(Vector3.ONE * 0.1) if bot._path else "no path"])
		if options.has("steps") and fmod(clock, 1.0) < delta:
			print("       %5.0f s at %s, speed %.1f, next %s, floor %.0f" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), Vector2(p.velocity.x, p.velocity.z).length(), bot._path[0].snapped(Vector3.ONE * 0.1) if bot._path else "none", rad_to_deg(p.get_floor_angle())])
		if stuck > 3.0 and fmod(stuck, 1.5) < delta:
			bot.tap("jump")
		if options.has("hands"):
			if time > limit and id.contains("Feeder"):       # another place to shoot from, then
				return
			if stuck > 5.0 and tries < 8:
				tries += 1
				print("       %5.0f s stuck at %s, steps aside, try %d" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), tries])
				await _step_aside(tries)
				stuck = 0.0
				continue
			if tries < 8 and time < limit * 4.0:
				continue
			await _help("cannot get to %s, %.1f m short" % [id, left])
		if stuck > 9.0 or time > limit:
			var push := KinematicCollision3D.new()
			for way in [bot._way().normalized() * 0.4]:
				if p.test_move(p.global_transform.translated(Vector3.UP * 0.1), way, push):
					print("       against %s, %s" % [level.get_path_to(push.get_collider()), push.get_normal().snapped(Vector3.ONE * 0.1)])
			moved += 1
			print("MOVED  %5.0f s from %s, %.1f m short of %s%s" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), left, id, ", in combat: %s" % [_foes()] if Game.in_combat() else ""])
			for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
				if e.alive and e.is_hunting() and e.hostile_to_player():
					e.take_hit(Hit.make(9999.0, &"blast", null, e.global_position, Vector3.UP))
			put(to + Vector3.UP * 0.3)
			await step(20)
			return

## As anybody does who is caught on something: back off to one side, with a jump, and try again.
func _step_aside(turn: int) -> void:
	_hands_off()
	key("back" if turn % 2 else "forward", true)
	key("left" if turn % 4 < 2 else "right", true)
	for i in 50 + turn * 10:
		if i % 40 == 20:
			tap("jump")
		await _tick()
	release()
	bot.active = true

## Who is left in every fight that is running, and where.
func _who() -> String:
	var out := PackedStringArray(["hunting " + str(_foes())])
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		if zone.running:
			out.append("%s wave %d, %d left: %s" % [zone.name, zone.wave, zone.remaining(), ", ".join(zone._alive.map(func(e: Enemy) -> String: return "%s %s%s" % [e.name, e.global_position.snapped(Vector3.ONE * 0.1), "" if e.is_hunting() else " idle"]))])
	return "; ".join(out)

func _foes() -> Array:
	return get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting() and e.hostile_to_player()).map(func(e: Enemy) -> String: return "%s %s" % [e.name, e.global_position.snapped(Vector3.ONE)])

func _do(r: Array) -> void:
	var what: String = r[2]
	if what == "":
		return
	if what == "puzzle":
		await _puzzle(level.find_child("Puzzle_rhythm", true, false))
		return
	if what == "ride":
		await _ride_home()
		return
	if what.begins_with("node "):
		await _burn(level.find_child(what.substr(5), true, false), r[1])
		return
	var time := 0.0
	while time < 200.0 and p.alive:
		if level.finished if what == "finished" else bool(Game.flag(StringName(what))):
			return
		time += 1.0 / Engine.physics_ticks_per_second
		if fmod(time, 40.0) < 0.02:
			_supply()                            # what lies about the hall
		await _tick()
	if not p.alive:
		return
	await _help("waited in vain for %s" % what)
	print("NEVER  %s after %.0f s, foes %s" % [what, time, _who()])
	if what != "finished":
		Game.set_flag(StringName(what))
	moved += 1

## Run at it, jump where the floor ends, and hold on until there is floor again.
func _leap(to: Vector3, id: String, tries := 3) -> void:
	var up := to.y > p.global_position.y - 3.0
	_hands_off()
	var space := p.get_world_3d().direct_space_state
	var time := 0.0
	var still := 0.0
	for k in 90:
		look(to)
		if not options.has("hands"):
			break
		await _tick()
	while time < 9.0 and p.alive and not (up and p.motor.on_ground and p.global_position.y < to.y - 5.0):
		look(to)
		key("forward", true)
		key("sprint", to.y > p.global_position.y - 3.0)
		var ahead := p.global_position + ((to - p.global_position) * Vector3(1, 0, 1)).normalized() * 0.5 + Vector3.UP * 0.5
		if options.has("steps") and fmod(time, 0.5) < 0.017:
			print("       leap %.1f s at %s, speed %s, ground %s, forward %s, sprint %s, yaw off %.2f, touches %s" % [time, p.global_position.snapped(Vector3.ONE * 0.1), p.velocity.snapped(Vector3.ONE * 0.1), p.motor.on_ground, Input.is_action_pressed(&"move_forward"), Input.is_action_pressed(&"sprint"), wrapf(p.view.yaw - atan2(-(to - p.global_position).x, -(to - p.global_position).z), -PI, PI), range(p.get_slide_collision_count()).map(func(k: int) -> String: return "%s %s" % [p.get_slide_collision(k).get_collider().name, p.get_slide_collision(k).get_normal().snapped(Vector3.ONE * 0.1)])])
		if p.motor.on_ground and to.y > p.global_position.y - 3.0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.6, Layers.WORLD)):
			tap("jump")
		await _tick()
		time += 1.0 / Engine.physics_ticks_per_second
		# Caught on a crease in the floor: a hop, as anybody would
		still = still + 1.0 / Engine.physics_ticks_per_second if p.velocity.length() < 0.2 and p.motor.on_ground else 0.0
		if options.has("hands") and still > 1.0:
			still = 0.0
			print("       %5.0f s caught at %s, hops over it" % [clock, p.global_position.snapped(Vector3.ONE * 0.1)])
			tap("jump")
		if ((p.global_position - to) * Vector3(1, 0, 1)).length() < 1.2 and p.motor.on_ground and absf(p.global_position.y - to.y) < 2.0:
			break
	release()
	bot.active = true
	if up and p.global_position.y < to.y - 5.0 and tries > 1:
		print("       %5.0f s fell at %s, once more" % [clock, id])
		await _go("third petal", PETAL, 75.0)
		await _leap(to, id, tries - 1)
		return
	if ((p.global_position - to) * Vector3(1, 0, 1)).length() > 3.0 or absf(p.global_position.y - to.y) > 3.0:
		await _help("leap %s failed" % id)
		moved += 1
		print("MOVED  %5.0f s, leap %s ended at %s" % [clock, id, p.global_position.snapped(Vector3.ONE * 0.1)])
		put(to + Vector3.UP * 0.4)
		await step(20)

## The bot lets go of its keys at once, or its late release would undo the first key pressed here.
func _hands_off() -> void:
	bot.active = false
	bot.release_all()

## In through the door, solve it, out again. There is no navigation mesh inside, on purpose.
func _puzzle(room: PuzzleRoom) -> void:
	_hands_off()
	for z: float in [1.6, -1.8, 1.4]:
		var aim := room.to_global(Vector3(0, 0, z))
		for k in 60 if options.has("hands") else 0:
			look(aim)
			await _tick()
		var time := 0.0
		while (p.global_position - aim).slide(Vector3.UP).length() > 0.5 and time < 12.0:
			look(aim)
			key("forward", true)
			time += 1.0 / Engine.physics_ticks_per_second
			await _tick()
		release()
		if time >= 12.0:
			await _help("cannot walk %s the puzzle room" % ("into" if z < 0.0 else "out of"))
			moved += 1
			print("MOVED  %5.0f s, could not walk %s the puzzle room, stood at %s, floor %s" % [clock, "into" if z < 0.0 else "out of", p.global_position.snapped(Vector3.ONE * 0.1), p.is_on_wall()])
			put(aim + Vector3.UP * 0.2)
		if z < 0.0:
			if not room.built():
				(room.get_node("Switch") as Switch).use(p)
			else:
				# By its own moves, as Tully would show them
				var puzzle := room.get_child(0) as QuietPuzzle
				print("       in the room at %s, floor of the room %.2f" % [p.global_position.snapped(Vector3.ONE * 0.01), room.global_position.y])
				var fingers: Node
				if options.has("hands"):
					fingers = load("res://puzzles/test/hands.gd").new()
					add_child(fingers)
					fingers.setup(p, puzzle, false)
					# Up to the drum by eye: this level has no paths in here
					var drum: Vector3 = (puzzle.next_move()[0] as Node3D).global_position
					for k in 420:
						if ((drum - p.global_position) * Vector3(1, 0, 1)).length() < 1.5:
							break
						look(drum)
						key("forward", k > 40)
						await _tick()
					release()
				for turn in 240 if fingers else 0:          # each tap is a press of E
					if puzzle.is_solved:
						break
					var tap_: Array = puzzle.next_move()
					if tap_:
						await fingers.make(tap_, false)
						if fingers.trouble:
							await _help("puzzle: %s" % [fingers.trouble])
					else:
						await _tick()
				if fingers:
					fingers.queue_free()
				for turn in 0 if fingers else 30:
					var move := puzzle.next_move()
					if puzzle.is_solved:
						break
					if move:
						await puzzle.make_move(move)
					else:
						await _tick()
				print("       puzzle solved %s" % puzzle.is_solved)
			for i in 600:
				if Game.flag(&"puzzle_rhythm"):
					break
				await _tick()
			if not Game.flag(&"puzzle_rhythm"):
				await _help("the puzzle was not solved")
				print("NEVER  puzzle_rhythm")
				Game.set_flag(&"puzzle_rhythm")
	bot.active = true

func _walkable(to: Vector3) -> bool:
	var way := NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, to, true, 5)
	return not way.is_empty() and way[-1].distance_to(to) < 1.0

func _sees(eye: Vector3, at: Vector3, f: FeverFeeder) -> bool:
	var ray := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, Layers.WORLD))
	return not ray or ray.collider == f

## `_go` stops within two metres of a place, where a bend of the wall may hide the feeder again: on to the very spot, and stand still there.
func _stand_to_see(from: Vector3, at: Vector3, f: FeverFeeder) -> bool:
	bot.active = true
	bot.goal = from
	for k in 600:
		if not p.alive or not is_instance_valid(f) or ((p.global_position - from) * Vector3(1, 0, 1)).length() < 0.4:
			break
		await _tick()
	_hands_off()
	for k in 20:
		await _tick()
	return is_instance_valid(f) and _sees(p.view.aim_origin(), at, f)

func _burn(node: FeverNode, stand: Vector3) -> void:
	if options.has("empty"):                     # empty=1: no rivets left for the feeders
		await _go("the room won", stand, 60.0)
		Game.loadout.reserve["rivets"] = 0
		Game.loadout.loaded[&"rivet_gun"] = 0
	for f: FeverFeeder in node._mine():
		if not p.alive:
			return
		var at := f.global_position + f.global_basis.y * f.radius
		# Where on the floor round here can it be seen from? Go there, and if the eye finds something in the way, to the next.
		# Nobody starts on a feeder with an empty gun while rivets lie about
		for k in 1200:
			if not options.has("lean") or _rivets() >= 12 or not p.alive:
				break
			bot.active = true
			await _tick()
			if k > 60 and _want == null:
				break
		var tried: Array[Vector3] = []
		for go in 12 if options.has("hands") else 4:
			var from := Vector3.INF
			for tries in 400:
				var q := NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, stand + Vector3(randf_range(-20, 20), randf_range(-26, 6), randf_range(-20, 20)))
				if q.distance_to(at) < 32.0 and tried.all(func(t: Vector3) -> bool: return t.distance_to(q) > 2.5) and _walkable(q) and _sees(q + Vector3.UP * 1.6, at, f) and (from == Vector3.INF or q.distance_to(p.global_position) < from.distance_to(p.global_position)):
					from = q
			if from == Vector3.INF:
				break
			tried.append(from)
			await _go(f.name, from, 40.0)
			if await _stand_to_see(from, at, f):
				break
		if not _sees(p.view.aim_origin(), at, f):
			await _help("no place to shoot %s from" % f.name)
			print("BLIND  no place to shoot %s at %s from" % [f.name, at.snapped(Vector3.ONE * 0.1)])
			f.smash()
			moved += 1
			continue
		var shots := 0
		var meets := {}
		var spot := p.global_position
		while is_instance_valid(f) and f.health > 0.0 and shots < 25 and p.alive:
			if Game.in_combat():
				bot.active = true
				await _tick()
				continue
			if options.has("lean") and _worth() == 0:       # nobody goes on clicking: look round, come back
				var wait := 0
				while p.alive and _worth() == 0 and wait < 2400:
					bot.active = true
					bot.goal = spot
					wait += 1
					await _tick()
				for k in 120:
					await _tick()
				await _go(f.name, spot, 30.0)
			if not _sees(p.view.aim_origin(), at, f) and not await _stand_to_see(spot, at, f):
				shots += 1                             # a fight has moved it, and it does not get back
				continue
			_hands_off()
			for k in 120:
				if _turn_to(at, 0.008):
					break
				await _tick()
			await _tick()
			_supply()
			var line := PhysicsRayQueryParameters3D.create(p.view.aim_origin(), at, Layers.SHOOTABLE, [p.get_rid()])
			line.collide_with_areas = true
			var ray := p.get_world_3d().direct_space_state.intersect_ray(line)
			var met := "nothing" if not ray else str(ray.collider.owner_body.name) if ray.collider is Hitbox else str(ray.collider.name)
			meets[met] = meets.get(met, 0) + 1
			var gun := &"breacher" if _rivets() == 0 and _shells() > 0 else &"rivet_gun"
			if options.has("lean") and p.arsenal.current != gun:
				if options.has("hands"):
					tap("slot3" if gun == &"breacher" else "slot2")
				else:
					p.arsenal.select(gun)
				for k in 60:
					await _tick()
			bot._mouse(MOUSE_BUTTON_LEFT, true)
			await _tick()
			await _tick()
			bot._mouse(MOUSE_BUTTON_LEFT, false)
			for k in 18:
				await _tick()
			if p.arsenal.loaded() == 0:
				bot._key("reload", true)
				await _tick()
				bot._key("reload", false)
				for k in 130:
					await _tick()
			shots += 1
		print("SHOT   %5.0f s %s with %d from %s, aimed at %s" % [clock, f.name if is_instance_valid(f) else "feeder", shots, p.global_position.snapped(Vector3.ONE * 0.1), meets])
		if is_instance_valid(f) and f.health > 0.0 and p.alive:
			await _help("%s holds after %d shots" % [f.name, shots])
			f.smash()
			moved += 1
	if not p.alive:
		return
	await _go("the node", stand, 120.0)
	await step(80)
	_hands_off()
	var use: Interactable = node.get_node("Use")
	var time := 0.0
	while not Game.flag(node.flag) and time < 70.0 and p.alive:
		time += 1.0 / Engine.physics_ticks_per_second
		_turn_to(use.use_point())
		key("use", p.interact.target == use)
		key("forward", p.global_position.distance_to(use.global_position) > 2.6)
		if fmod(time, 1.5) < 0.02 and time > 1.0 and p.global_position.distance_to(use.global_position) > 3.4:
			tap("jump")
		await _tick()
	release()
	bot.active = true
	print("BURNT  %5.0f s %s %s" % [clock, node.name, "by hand" if Game.flag(node.flag) else "NOT, stood %.1f m off, open %s, sees %s" % [p.global_position.distance_to(node.global_position), node.is_open, p.interact.target if "interact" in p else ""]])
	if not Game.flag(node.flag) and p.alive:
		await _help("%s cannot be burnt" % node.name)
		moved += 1
		node.burn()

func _ride_home() -> void:
	_hands_off()
	var canal: FeverCanal = level.find_child("Canal", true, false)
	var c: FeverClot
	var time := 0.0
	# Wait for one to rest at the dock, then hop on
	while time < 60.0:
		time += 1.0 / Engine.physics_ticks_per_second
		await _tick()
		for r in canal.rafts:
			if r.branch == "spring" and r.orbit < 0.0 and absf(r.along - canal.dock_at) < 0.8:
				c = r
		if c:
			break
	if not c:
		print("RIDE   no clot came to the dock")
		return
	bot.active = true
	bot.raft = c
	var off := 0.0
	var falls := 0
	time = 0.0
	while p.alive and time < 260.0:
		await _tick()
		time += 1.0 / Engine.physics_ticks_per_second
		if p.global_position.distance_to(canal.basin) < 13.0:
			break
		if bot.raft and (bot.raft as FeverClot).riding():
			off = 0.0
			continue
		# Knocked off: on to the next one within reach, or wade with the stream
		off += 1.0 / Engine.physics_ticks_per_second
		if off < 3.0 or fmod(off, 0.5) > 0.02:
			continue
		if off < 3.03:
			falls += 1
			print("RIDE   %5.0f s off the raft at %s" % [clock, p.global_position.snapped(Vector3.ONE * 0.1)])
		bot.raft = null
		for r in canal.rafts:
			if r.global_position.distance_to(p.global_position) < 6.0 and r.orbit < 0.0:
				bot.raft = r
		bot.wade = p.global_position + canal.current(p.global_position).normalized() * 4.0
		var near := INF
		for id: String in canal.paths:
			for k in range(0, int(canal.length(id)) - 4, 2):
				var d: float = canal.at(id, k)[0].distance_to(p.global_position)
				if d < near:
					near = d
					bot.wade = canal.at(id, k + 5.0)[0]
	print("RIDE   %5.0f s at %s after %.0f s, off the raft %d times" % [clock, p.global_position.snapped(Vector3.ONE * 0.1), time, falls])
	bot.raft = null
	bot.wade = Vector3.INF

## The hall's own way into Relay Four, on foot, and what is in it.
func mouth() -> void:
	var space := p.get_world_3d().direct_space_state
	for x in range(18, 28):
		var from := Vector3(x, 1.0, 19.0 + minf(x - 18, 7) * 0.4)
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4, Layers.WORLD))
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 6, Layers.WORLD))
		print("   x %d floor %.2f %s, roof %.2f %s" % [x, down.position.y if down else -9.0, level.get_path_to(down.collider) if down else "", up.position.y if up else 99.0, level.get_path_to(up.collider) if up else ""])
	put(Vector3(16, 0.4, 17.5))
	await step(20)
	for to: Vector3 in [Vector3(22, 0, 20.4), Vector3(26, 0, 21.8), Vector3(34, 0, 22)]:
		for i in 60 * 5:
			look(to)
			key("forward", true)
			await step()
			if ((p.global_position - to) * Vector3(1, 0, 1)).length() < 0.7:
				break
		say("towards %s" % to)
	release()

## Save in the middle of the siege, load again: does it come back, end, and open the gate?
func siege() -> void:
	for f: StringName in [&"l4_hub", &"warden_truce", &"l4_garden", &"l4_canal", &"l4_nursery"]:
		Game.set_flag(f)
	put(Vector3(3, 0.2, 8))
	var hold := level.find_child("Hold", true, false) as EncounterZone
	await step(60 * 12)
	say("before: running %s, wave %d, %d foes" % [hold.running, hold.wave, hold.remaining()])
	Game.level_states[String(level.level_id)] = level.save_state()
	level.queue_free()
	await get_tree().process_frame
	level = load(SCENE).instantiate()
	add_child(level)
	await step(6)
	p = level.player
	p.invulnerable = true
	put(Vector3(3, 0.2, 8))
	hold = level.find_child("Hold", true, false)
	await step(60 * 6)
	say("loaded: running %s, wave %d, %d foes, gate %s" % [hold.running, hold.wave, hold.remaining(), Game.flag(&"l4_gate")])
	for i in 60:
		for e: Enemy in hold._alive.duplicate():
			if is_instance_valid(e) and e.alive:
				e.take_hit(Hit.make(9999.0, &"blast", null, e.global_position, Vector3.UP))
		await step(60)
		if hold.done:
			break
	await step(60 * 8)
	var gate := level.find_child("Gate", true, false) as FeverValve
	say("ended: done %s, gate flag %s, gate open %s" % [hold.done, Game.flag(&"l4_gate"), gate.passable()])

## The real puzzle room: in at the door, solve it, out again, and does the level notice?
func nerve() -> void:
	p.health_changed.connect(func(_v: float) -> void: pass)
	bot = Walker.new()
	bot.setup(p, &"competent", 1)
	add_child(bot)
	_hands_off()
	var room := level.find_child("Puzzle_rhythm", true, false) as PuzzleRoom
	put(room.to_global(Vector3(0, 0.3, 4.0)))
	await step(20)
	say("outside, real room %s" % room.built())
	var space := p.get_world_3d().direct_space_state
	for k in 23:
		var row := ""
		for x: float in [-0.8, 0.0, 0.8]:
			var from := room.to_global(Vector3(x, 1.2, 1.8 - k * 0.1))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, Layers.WORLD))
			var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 3.0, Layers.WORLD))
			row += "%6.2f/%.1f" % [hit.position.y - room.global_position.y if hit else -9.0, up.position.y - room.global_position.y if up else 9.0]
		print("   z %.1f floor/roof %s" % [1.8 - k * 0.1, row])
	await _puzzle(room)
	bot.active = false
	bot.release_all()
	say("outside again; healed flag %s, moved %d" % [Game.flag(&"l4_nursery"), moved])
	for id: String in ["Canal", "GreatValve", "Rig", "GardenNode", "CanalNode", "GardenRage", "CanalRage", "LastRing", "Hold", "Underneath", "Gate", "WardenScene", "Meeting", "HubSeen", "TheEnd", "KinTrigger", "KinA", "KinB", "KinC", "KinD", "TendC", "TendD"]:
		var n := level.find_child(id, true, false)
		if not n or room.is_ancestor_of(n):
			print("WRONG  find_child %s gives %s" % [id, n])
	for n in room.find_children("*", "", true, false):
		if n is Zone or n is EncounterZone or String(n.name).begins_with("Lantern"):
			print("WRONG  %s inside the puzzle" % n.name)
	bot.queue_free()

## Up the petal stair from every side of the garden's floor, nobody else about.
## Is there a way on foot, from the start or from any save, to everything that can be picked up? Drops with no way back count.
func pickups() -> void:
	await step(90)
	var map := p.get_world_3d().navigation_map
	var starts: Array[Vector3] = [p.global_position]
	for c: Checkpoint in level.find_children("*", "Checkpoint", true, false):
		starts.append(c.global_position)
	var out := 0
	var all := level.find_children("*", "Pickup", true, false)
	for t: Pickup in all:
		var least := INF
		for from in starts:
			var query := NavigationPathQueryParameters3D.new()
			query.map = map
			query.start_position = from
			query.target_position = t.global_position
			query.path_search_max_polygons = 0
			query.navigation_layers = 5
			var result := NavigationPathQueryResult3D.new()
			NavigationServer3D.query_path(query, result)
			if result.path.size():
				least = minf(least, result.path[-1].distance_to(t.global_position))
		if least > 1.1:
			out += 1
			print("OUT OF REACH %s at %s, the way ends %.1f m short" % [t.name, t.global_position.snapped(Vector3.ONE * 0.1), least])
	print("PICKUPS %d, %d not to be reached on foot" % [all.size(), out])

## Can everything that lies about be had by hand? From standing places round each thing the player walks at it with the key held, looking by mouse;
## what is read is read with E. Says from how many of twelve sides there is room to come. Only the approach is put in place, not the taking.
func things() -> void:
	options["hands"] = "1"
	options["no walk"] = "1"
	bot = Walker.new()
	bot.setup(p, &"competent", 1)
	bot.active = false
	add_child(bot)
	for z: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		z.done = true
	await step(90)
	var map := p.get_world_3d().navigation_map
	var space := p.get_world_3d().direct_space_state
	var bad := 0
	var all: Array = level.find_children("*", "Pickup", true, false) + level.find_children("*", "LogEntry", true, false)
	if options.has("spots"):                 # spots=x,z,x,z: is this open floor, in sight from all round?
		var n: PackedFloat64Array = String(options.spots).split_floats(",")
		for i in range(0, n.size(), 3):
			var q := NavigationServer3D.map_get_closest_point(map, Vector3(n[i], n[i + 1], n[i + 2]))
			var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 2.2, q + Vector3.DOWN * 2.0, Layers.WORLD))
			var open := 0
			for k in 16:
				var eye := q + Vector3(sin(k * TAU / 16.0) * 2.5, 1.7, cos(k * TAU / 16.0) * 2.5)
				open += int(not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, q + Vector3.UP * 0.2, Layers.WORLD)))
			print("SPOT %s %s: floor %.2f, %s, seen from %d of 16" % [i / 3, Vector3(n[i], n[i + 1], n[i + 2]), top.position.y if top else NAN, top.collider.name if top else "-", open])
		return
	for t: Node3D in all:
		if options.has("brief") and not String(t.name) in options.brief.split(","):
			continue
		if options.has("only") and not String(t.name).contains(options.only):
			continue
		if not is_instance_valid(t):
			continue
		var id := String(t.name)
		var at := t.global_position
		var box := t as Pickup
		if box:
			box.show()
			box.process_mode = Node.PROCESS_MODE_INHERIT
		var sides: Array[Vector3] = []
		var near := INF
		for k in 12:
			for r: float in [2.6, 1.8, 1.2]:
				var want := at + Vector3(sin(k * TAU / 12.0), 0, cos(k * TAU / 12.0)) * r
				var q := NavigationServer3D.map_get_closest_point(map, want)
				near = minf(near, q.distance_to(at))
				if ((q - want) * Vector3(1, 0, 1)).length() > 0.4 or absf(q.y - at.y) > 1.6:
					continue
				var ray := PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.3, at + Vector3.UP * 0.25, Layers.WORLD)
				var hit := space.intersect_ray(ray)
				if hit and hit.position.distance_to(at) > 0.6:
					continue
				sides.append(q)
				break
		var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.2, at + Vector3.DOWN * 3.0, Layers.WORLD))
		var sunk: float = under.position.y - at.y if under else -9.0
		if sunk > 0.2:
			var seen := 0
			for k in 16:                            # from the eye of somebody standing round it: how often is it hidden?
				var eye := at + Vector3(sin(k * TAU / 16.0) * 2.5, 1.7, cos(k * TAU / 16.0) * 2.5)
				var way := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 0.15, Layers.WORLD))
				seen += int(not way or way.position.distance_to(at) < 0.3)
			print("COVERED %s at %s: %s is %.1f m above it, floor by the paths %.1f; seen from %d of 16 sides" % [id, at.snapped(Vector3.ONE * 0.1), level.get_path_to(under.collider), sunk, NavigationServer3D.map_get_closest_point(map, at).y - at.y, seen])
		elif sunk < -0.5:
			print("HANGS  %s at %s: the floor is %.1f m below it" % [id, at.snapped(Vector3.ONE * 0.1), -sunk])
		var got := [false]
		if not box:
			(t as LogEntry).used.connect(func(_p: Player) -> void: got[0] = true)
		var had := 0
		for from in sides:
			if had and options.get("all", "") == "":
				break
			Game.loadout.reserve["rivets"] = 0
			Game.loadout.reserve["shells"] = 0
			Game.loadout.injectors = 0
			Game.loadout.flares = 0
			put(from + Vector3.UP * 0.15)
			await step(25)
			for k in 300:
				if not is_instance_valid(t) or t.is_queued_for_deletion() or got[0]:
					break
				var flat := ((at - p.global_position) * Vector3(1, 0, 1)).length()
				var facing := _turn_to(at + Vector3.UP * (0.0 if not box else 0.3), 0.3)
				key("forward", facing and flat > (0.2 if box else 1.1))
				key("use", not box and p.interact.target == t and k % 10 < 5)
				if k % 90 == 89:
					tap("jump")
				await _tick()
			release()
			if not is_instance_valid(t) or t.is_queued_for_deletion() or got[0]:
				had += 1
		if not had:
			bad += 1
		print("%s %s at %s: room on %d sides of 12%s" % ["HAD   " if had else "NOT HAD", id, at.snapped(Vector3.ONE * 0.1), sides.size(), "" if had else ", nearest floor %.1f m" % near])
	print("THINGS %d, not had %d" % [all.size(), bad])

## The jump in the gardens, by keys alone, from places all over the petal before it.
func gap() -> void:
	options["hands"] = "1"
	_take_charge()
	for z: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		z.done = true
	await step(60)
	var over := 0
	var from: Array[Vector3] = [PETAL, Vector3(-73.5, 16.9, 1.9), Vector3(-74.2, 16.9, 2.0), Vector3(-73, 16.9, 2.0), Vector3(-72.5, 16.5, 2.0), Vector3(-73.5, 16.2, 0.5), Vector3(-73.0, 17.4, 3.0), Vector3(-74.0, 17.8, 4.0), Vector3(-72.6, 17.2, 3.5), Vector3(-73.4, 17.9, 4.4)]
	for at in from:
		put(at + Vector3.UP * 0.3)
		await step(30)
		_hands_off()
		for k in 90:
			look(BEYOND)
			await _tick()
		var time := 0.0
		while time < 5.0 and p.global_position.y > 14.5:
			look(BEYOND)
			key("forward", true)
			key("sprint", true)
			var ahead := p.global_position + ((BEYOND - p.global_position) * Vector3(1, 0, 1)).normalized() * 0.5 + Vector3.UP * 0.5
			if p.motor.on_ground and not p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.6, Layers.WORLD)):
				tap("jump")
			if options.has("steps") and fmod(time, 0.5) < 0.017:
				print("       %.1f s at %s, speed %s, ground %s, mode %s, forward %s" % [time, p.global_position.snapped(Vector3.ONE * 0.1), p.velocity.snapped(Vector3.ONE * 0.1), p.motor.on_ground, p.motor.mode, Input.is_key_pressed(KEY_W)])
			await _tick()
			time += 1.0 / 60.0
			if p.motor.on_ground and p.global_position.z > 7.0 and p.global_position.y > 17.5:
				break
		release()
		var made := p.global_position.z > 7.0 and p.global_position.y > 17.5
		over += int(made)
		print("GAP    from %s: %s in %.1f s, now at %s" % [at, "over" if made else "NOT OVER", time, p.global_position.snapped(Vector3.ONE * 0.1)])
	print("GAPS   %d of %d over" % [over, from.size()])

## snag=x,y,z,x,y,z: from the first place walk towards the second with the key held; where it stops, what is it against, and what frees it?
func snag() -> void:
	options["hands"] = "1"
	_take_charge()
	var n := String(options.snag).split_floats(",")
	var at := Vector3(n[0], n[1], n[2])
	var to := Vector3(n[3], n[4], n[5])
	for z: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		z.done = true
	await step(60)
	for way: String in ["", "jump", "left", "right"]:
		put(at + Vector3.UP * 0.3)
		_hands_off()
		await step(20)
		for k in 260:
			if k < 60 or way == "":
				look(to)
			key("forward", k >= 60)
			key("sprint", k >= 60 and options.has("run"))
			if k == 200 and way:
				tap(way)
				key(way, way != "jump")
			await _tick()
			if k == 199:
				print("SNAG   forward 2.3 s: at %s, speed %s, floor angle %.0f, on wall %s" % [p.global_position.snapped(Vector3.ONE * 0.01), p.velocity.snapped(Vector3.ONE * 0.1), rad_to_deg(p.get_floor_angle()), p.is_on_wall()])
				for i in p.get_slide_collision_count():
					var c := p.get_slide_collision(i)
					print("SNAG     against %s, at %s, normal %s" % [level.get_path_to(c.get_collider()), (c.get_position() - p.global_position).snapped(Vector3.ONE * 0.01), c.get_normal().snapped(Vector3.ONE * 0.01)])
				var push := KinematicCollision3D.new()
				var dir := ((to - p.global_position) * Vector3(1, 0, 1)).normalized()
				for up: float in [0.0, 0.1, 0.2, 0.42]:
					if p.test_move(p.global_transform.translated(Vector3.UP * up), dir * 0.3, push):
						print("SNAG     %.2f m up: against %s at %s, normal %s" % [up, level.get_path_to(push.get_collider()), (push.get_position() - p.global_position).snapped(Vector3.ONE * 0.01), push.get_normal().snapped(Vector3.ONE * 0.01)])
		release()
		print("SNAG   then %s: at %s" % [way if way else "nothing", p.global_position.snapped(Vector3.ONE * 0.1)])

func stair() -> void:
	p.invulnerable = true
	bot = Walker.new()
	bot.setup(p, &"competent", 1)
	add_child(bot)
	for z: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		z.done = true
	for from: Vector3 in [Vector3(-49, -0.7, 2.5)] if options.has("steps") else [Vector3(-49, -0.7, 2.5), Vector3(-60, -0.7, 6), Vector3(-56, -0.7, 9), Vector3(-62, -0.7, 9), Vector3(-66, -0.7, 9), Vector3(-72, -0.7, 8), Vector3(-65, -0.7, -5)]:
		put(from)
		await step(20)
		var was := clock
		var helps := moved
		await _go("garden shelf", Vector3(-50, 10.5, 2), 45.0)
		print("STAIR  from %s: %s in %.0f s, helps %d" % [from, p.global_position.snapped(Vector3.ONE * 0.1), clock - was, moved - helps])
		was = clock
		helps = moved
		await _go("third petal", PETAL, 45.0)
		print("PETAL  %s in %.0f s, helps %d" % [p.global_position.snapped(Vector3.ONE * 0.1), clock - was, moved - helps])
		was = clock
		helps = moved
		await _leap(BEYOND, "garden gap")
		await _go("garden top", Vector3(-59, 26, 16.8), 60.0)
		print("TOP    %s in %.0f s, helps %d" % [p.global_position.snapped(Vector3.ONE * 0.1), clock - was, moved - helps])

## A closing valve and a fight that is still on: whoever is behind the valve no longer counts, whoever is in front of it does, and it waits for a
## partner who is further back.
func valves() -> void:
	Game.set_flag(&"l4_gate")
	Game.set_flag(&"l4_bore")
	var rig: FeverRig = level.rig
	for z: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		z.done = true
	for pair: Array in [["Closing0", "Bore1", 71.0], ["Closing1", "Bore2", 125.0], ["Closing2", "Bore3", 173.0]]:
		var v: FeverValve = level.find_child(pair[0], true, false)
		var zone: EncounterZone = level.find_child(pair[1], true, false)
		var ring := rig.distance(v.global_position)
		var partner := CoopPartner.new()
		level.add_child(partner)
		partner.global_position = rig.at(ring - 6.0) + Vector3.UP
		partner.set_physics_process(false)
		Coop.people.partner = partner
		put(rig.at(pair[2] + 3.0) + Vector3.UP * 0.3)
		zone.done = false
		zone.running = true
		zone.wave = zone.waves.size()
		for s: float in [ring - 8.0, ring - 20.0, pair[2] + 9.0]:
			var e: Enemy = (load("res://enemies/host.tscn") as PackedScene).instantiate()
			zone.add_child(e)
			e.global_position = rig.at(s) + Vector3.UP * 0.2
			e.process_mode = Node.PROCESS_MODE_DISABLED
			zone._adopt(e)
		await step(240)
		var waits := v.want and zone.remaining() == 3
		partner.global_position = p.global_position
		await step(240)
		var left := zone.remaining()
		print("VALVE  %s: waits for the partner %s; then shut %s with %d of 3 left, nearest %.0f m off, fight on %s  %s" % [pair[0], waits, not v.passable(), left,
			zone._alive[0].global_position.distance_to(p.global_position) if left else -1.0, zone.running, "ok" if waits and not v.passable() and left == 1 and zone.running else "FAIL"])
		for e: Enemy in zone._alive.duplicate():
			e.queue_free()
		Coop.people.partner = null
		partner.queue_free()
		await step(10)
		print("VALVE  %s is over once the last is gone: %s" % [pair[1], "ok" if zone.done else "FAIL"])
