extends Node
# Plays level 1 with keys and mouse only: nothing here calls use(), opens a door or moves the player,
# except after a step is reported STUCK (counted, and the walk then fails).
# Steps: [name, how, where, extra].
#   go      walk there; doors on the way are opened by hand
#   use     walk there, look at Play/<extra> and hold the button until its flag is set
#   take    walk there, look at Play/<extra>, press once
#   leap    from <extra>, run at <where> and jump at the edge
#   down    get on at the ladder head at <where> and climb down Play/<extra>
#   up      climb Play/<extra>, ending near <where>
#   puzzle  go into Play/<extra>, a PuzzleRoom, solve it and come out: throws the stand-in's switch, or calls solve() on the real one
#   clear   wait there until Play/<extra> is won

const STEPS := [
	["jetty", "go", Vector3(2, 0, 71.6), ""],
	["gap", "leap", Vector3(2, 0, 58), Vector3(2, 0, 70.6)],
	["yard", "go", Vector3(2, 0, 30), ""],
	["blast door", "go", Vector3(2, 0, 6.4), ""],
	["airlock", "go", Vector3(2, 0, 0), ""],
	["reception", "go", Vector3(2, 0, -12), ""],
	["spanner", "take", Vector3.INF, "Spanner"],
	["canteen", "go", Vector3(2, 0, -28), ""],
	["dorms", "go", Vector3(-20, 0, -30), ""],
	["dorm breaker", "use", Vector3(-37.8, 0, -26), "BreakerDorms"],
	["dorms won", "clear", Vector3(-34, 0, -26), "CommonFight"],
	["workshop", "go", Vector3(24, 0, -30), ""],
	["rivet gun", "take", Vector3.INF, "RivetGun"],
	["shop won", "clear", Vector3(30.5, 0, -29.4), "ShopFight"],
	["shop breaker", "use", Vector3(28, 4, -37.8), "BreakerShop"],
	["hub again", "go", Vector3(-1, 0, -28), ""],
	["ladder down", "down", Vector3(-6, 0, -28.8), "LadderSump"],
	["tunnel", "go", Vector3(7, -6.2, -40), ""],
	["tunnel breaker", "use", Vector3(-14, -4, -46.4), "BreakerTunnel"],
	["ladder up", "up", Vector3(-18, 0, -49), "LadderSafe"],
	["safe room", "go", Vector3(-14, 0, -48), ""],
	["overlook", "go", Vector3(2, 0, -56), ""],
	["pump hall", "go", Vector3(22, 0, -66), ""],
	["main switch", "use", Vector3(39.4, 0, -85.8), "MainSwitch"],
	["pumps won", "clear", Vector3(32, -4, -76), "PumpFight"],
	["boiler", "puzzle", Vector3.INF, "Puzzle_boiler"],
	["shaft door", "go", Vector3(2, 0, -63.4), ""],
	["stairs one", "go", Vector3(-9.2, -4, -72.4), ""],
	["listening post", "puzzle", Vector3.INF, "Puzzle_post_1"],
	["stairs two", "go", Vector3(-10.2, -8, -81.6), ""],
	["gallery", "go", Vector3(-26, -14, -80), ""],
	["past the arch", "go", Vector3(-31.5, -14.2, -92), ""],
	["lift station", "go", Vector3(-1, -24, -100), ""],
	["lift", "use", Vector3(2, -24, -102.2), "LiftSwitch"],
]
const REACH := 1.5

## The test bot, but its paths do not give up after 4096 polygons.
class Walker extends Bot:
	var _held := 0.0
	var _anchor := Vector3.INF
	var _hops := 0
	var _since := 0.0
	var _aside := 0.0
	var _side := 1.0
	## Goes through crawls as well, where nothing else leads there: in a fight it may end up in one.
	var crawls := false

	static func path(who: Player, to: Vector3, from := Vector3.INF, layers := 5) -> PackedVector3Array:
		var query := NavigationPathQueryParameters3D.new()
		query.map = who.get_world_3d().navigation_map
		query.start_position = who.global_position if from == Vector3.INF else from
		query.target_position = to
		query.path_search_max_polygons = 0
		# 4 is the drops with no way back: enemies keep off them, people do not
		query.navigation_layers = layers
		var result := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(query, result)
		return result.path

	func way_to(to: Vector3) -> PackedVector3Array:
		var on_foot := path(player, to)
		if not crawls or on_foot and on_foot[-1].distance_to(to) < 1.6:
			return on_foot
		var low := path(player, to, Vector3.INF, 7)
		if not low or on_foot and low[-1].distance_to(to) > on_foot[-1].distance_to(to) - 1.0:
			return on_foot
		# On from the stretch it is on: a crawl is one, and a path begun in the middle of it would lead back to its mouth
		var here := player.global_position
		for i in range(low.size() - 1, 0, -1):
			if Geometry3D.get_closest_point_to_segment(here, low[i - 1], low[i]).distance_to(here) < 0.9:
				return low.slice(i)
		return low

	func _way() -> Vector3:
		_path_wait -= get_physics_process_delta_time()
		if _path_wait <= 0.0:
			_path_wait = 0.4
			_path = way_to(goal)
		while _path.size() > 1 and _reached(_path[0]):
			_path.remove_at(0)
		var on := (_path[0] - player.global_position) * Vector3(1, 0, 1) if _path else Vector3.ZERO
		return on.normalized().cross(Vector3.UP) * _side * 2.0 if _aside > 0.0 else on

	## Steps on the floor above, or below it, are nobody's fight.
	func _look_around(delta: float) -> void:
		super(delta)
		for e: Variant in _known.keys():
			if is_instance_valid(e) and not _known[e].get("clear", false) and absf(e.global_position.y - player.global_position.y) > 3.0:
				_known.erase(e)

	## Close enough to turn for the next corner without cutting this one.
	func _reached(at: Vector3) -> bool:
		var off := at - player.global_position
		return Vector2(off.x, off.z).length() < 0.45 and absf(off.y) < 1.2

	## Held up by something low: hop it, as anyone would. Still there after two hops: try round it, one side and then the other.
	func _move(delta: float) -> void:
		_aside -= delta
		_since += delta
		super(delta)
		var here := player.global_position
		if goal == Vector3.INF or _target or Story.in_cutscene or here.distance_to(goal) < 1.6 or here.distance_to(_anchor) > 0.4:
			_anchor = here
			_held = 0.0
		_held += delta
		if _held > 0.7:
			_held = 0.0
			_hops = _hops + 1 if _since < 4.0 else 1
			_since = 0.0
			tap("jump", 0.35)
			if _hops % 2 == 0:
				_aside = 0.7
				_side = -_side

## What is played: these, or those of a stage that extends this one.
var steps: Array = STEPS
var trace := false
## Seconds between the notes at the listening post, struck by hand; 0: it solves itself.
var slow := 0.0
var clock := 0.0
var hurt := 0.0
var stuck := 0
var dead := false
var saved := 0.0
## What the program that runs a stage ends with: true until the stage has seen what it is there to see.
var fell_short := true
## retry=1: a death is told, and the walk goes on from the last save, as a player would. More than so many at one save is a failure.
const LIVES := 6
var deaths := 0
## Step that was on its way when a save was made, by its name; and how often somebody died who had come from there.
var _step_at := {"": 0}
var _deaths_at := {}
var _doing := 0

var _bot: Bot
var _player: Player
var _level: Level
## So many seconds without getting nearer, with nobody about, and it is helped on.
var patience := 12.0
var _last := 100.0
var _pressed := 0.0
## Fell down a hole in a fight: what hunts them waits at its head, so they climb before it is over.
var _climbs_out := false

func play(args: PackedStringArray) -> void:
	var opt := {from = "0", to = "99", skill = "competent", seed = "1"}
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://walk_l1.json"
	SaveFile.erase()
	seed(int(opt.seed))
	trace = opt.has("trace")
	slow = float(opt.get("slow", "0"))
	Game.level_id = &"l1_station"
	Game.loadout = Loadout.new()
	if int(opt.from) == 0:
		Game.reached = ["l1_station"]     # a new game: empty hands, not the level's test loadout
	Game.finished.connect(func(_a: Variant = null, _b: Variant = null) -> void: pass) if Game.has_signal(&"finished") else null
	get_tree().change_scene_to_file("res://levels/l1_station/l1_station.tscn")
	for i in 20:
		await get_tree().physics_frame
	Game.checkpoint_reached.connect(func() -> void:
		saved = clock
		_step_at[Game.checkpoint_id] = _doing
		_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	_into_the_level(opt)
	if opt.has("film"):
		var watch: Node = preload("res://levels/l1_station/test/watch.gd").new()
		add_child(watch)
		watch.begin(opt)
	var i := int(opt.from)
	_step_at[""] = i
	if i > 0:
		await _jump_in(i)
	while i < steps.size() and i <= int(opt.to):
		_doing = i
		var began := clock
		await _step(steps[i])
		await _gather()
		if dead:
			i = await _back_to_the_save(steps, i, opt)
			if i < 0:
				return
			continue
		_say("%-15s %4.0f s, %s" % [steps[i][0], clock - began, _state()])
		i += 1
	for k in 120:
		await _tick()
	fell_short = stuck > 0 or int(opt.to) >= steps.size() - 1 and not _level.finished
	print("WALK %s in %.0f s, hurt %d, stuck %d, deaths %d %s" % ["COMPLETE" if _level.finished and not stuck else ("finished with help" if _level.finished else "NOT FINISHED"), clock, hurt, stuck, deaths, _deaths_at])

## This level's player, and a new bot for them: at the start, and after each death.
func _into_the_level(opt: Dictionary) -> void:
	_level = Game.level
	_player = _level.player
	_player.invulnerable = opt.has("calm")
	_last = _player.health
	dead = false
	_player.health_changed.connect(_note_health)
	_player.died.connect(func(hit: Hit) -> void:
		dead = true
		_say("%.0f s since the last save, %s, %s" % [clock - saved, Game.checkpoint_id, _state()])
		_say("DIED at %s to %s" % [_here(), (hit.source.get("id") if hit.source is Enemy else hit.source.name) if is_instance_valid(hit.source) else str(hit.kind)]))
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		zone.started.connect(func() -> void: _say("fight %s, %s" % [zone.name, _state()]))
		zone.completed.connect(func() -> void: _say("won %s, %s" % [zone.name, _state()]))
	_bot = _new_bot()
	_bot.setup(_player, StringName(opt.skill), int(opt.seed) + deaths)
	add_child(_bot)

func _new_bot() -> Bot:
	var walker := Walker.new()
	walker.crawls = true
	return walker

## After a death: the step to go on with, or -1 if this was the end of the walk.
func _back_to_the_save(plan: Array, at: int, opt: Dictionary) -> int:
	var title: String = plan[at][0]
	if _player.alive or not opt.has("retry"):
		print("WALK FAILED: %s on the way to '%s'" % ["gave up" if _player.alive else "died", title])
		return -1
	deaths += 1
	var save := Game.checkpoint_id
	_deaths_at[save] = _deaths_at.get(save, 0) + 1
	if _deaths_at[save] > LIVES:
		print("WALK FAILED: died %d times after the save %s, the last time on the way to '%s'" % [_deaths_at[save], save, title])
		return -1
	_bot.release_all()
	_bot.queue_free()
	await get_tree().create_timer(2.0).timeout
	await Game.retry()
	for i in 20:
		await get_tree().physics_frame
	_into_the_level(opt)
	var next: int = _step_at.get(Game.checkpoint_id, _step_at[""])
	_say("BACK at the save '%s' after death %d, on to '%s', %s" % [Game.checkpoint_id, deaths, plan[next][0], _state()])
	return next

## For working on a late part: grants what the earlier steps would have.
func _jump_in(at: int) -> void:
	# The level listens to its flags only once the landing scene is over
	Story.stop()
	for i in 60:
		await get_tree().physics_frame
	if at > 20:
		for id: String in ["WashroomBite", "CommonFight", "ShopFight", "HubAmbush", "TunnelFight"]:
			(_find(id) as EncounterZone).done = true
	for i in at:
		var s: Array = steps[i]
		if s[1] in ["use", "take"]:
			var node := _find(s[3])
			if node is Interactable:
				(node as Interactable).use(_player)
			elif node is Pickup:
				(node as Pickup).take(_player)
			if s[1] == "use":
				Game.set_flag(StringName(str(node.get("flag"))))
			if s[3] == "MainSwitch":
				Story.stop()
	for k in range(at - 1, -1, -1):
		if steps[k][1] != "clear" and steps[k][2] != Vector3.INF:
			_player.global_position = steps[k][2] + Vector3.UP * 0.3
			break
	for i in 30:
		await get_tree().physics_frame

func _step(s: Array) -> void:
	match s[1]:
		"go": await _walk(s[2], s[0])
		"use", "take": await _use(s)
		"leap": await _leap(s[3], s[2], s[0])
		"down": await _down(s[2], _find(s[3]), s[0])
		"up": await _up(s[2], _find(s[3]), s[0])
		"puzzle": await _puzzle(_find(s[3]), s[0])
		"clear": await _clear(s[2], _find(s[3]), s[0])

## Whether the bot steers, or this script presses the keys itself.
func _hands(bot: bool) -> void:
	_bot.release_all()
	_bot.set_physics_process(bot)

## Pick up what lies near, as anyone would. Never counts as stuck.
func _gather() -> void:
	for p: Node in _level.find_children("*", "Pickup", true, false):
		if not is_instance_valid(p) or StringName(p.get("kind")) not in Pickup.AUTO or dead:
			continue
		var at := (p as Pickup).global_position
		if absf(at.y - _player.global_position.y) > 1.8 or at.distance_to(_player.global_position) > 9.0 or _left(at) > 14.0:
			continue
		_bot.goal = at
		var time := 0.0
		while time < 6.0 and is_instance_valid(p) and p.is_inside_tree() and not dead and not _busy():
			await _tick()
			time += 1.0 / 60.0
	_bot.goal = Vector3.INF

func _tick() -> void:
	await get_tree().physics_frame
	clock += 1.0 / Engine.physics_ticks_per_second

func _busy() -> bool:
	return Story.in_cutscene or Game.in_combat() or is_instance_valid(_bot._target)

func _walk(goal: Vector3, title: String, within := REACH) -> void:
	_hands(true)
	_bot.goal = goal
	var best := INF
	var still := 0.0
	var seconds := 0.0
	var alone := 0.0
	while not dead:
		await _tick()
		if Story.in_cutscene:
			continue
		seconds += 1.0 / 60.0
		var gap := _player.global_position - goal
		if Vector2(gap.x, gap.z).length() < within and absf(gap.y) < 1.6 and _player.is_on_floor() and (_climbs_out or not _busy()):
			break
		if trace and fmod(seconds, 4.0) < 1.0 / 60.0:
			_say("   %s, %s, goal %s, %s, sees %s" % [_state(), title, _bot.goal.snapped(Vector3.ONE * 0.1), "in combat" if Game.in_combat() else "quiet",
				"%s in %s at %s, state %d" % [_bot._target.id, _bot._target.get_parent().name, _bot._target.global_position.snapped(Vector3.ONE * 0.1), _bot._target.state] if is_instance_valid(_bot._target) else "nothing"])
		# A fight, but nobody in sight: go and look for them
		alone = alone + 1.0 / 60.0 if Game.in_combat() and not is_instance_valid(_bot._target) else 0.0
		_bot.goal = _nearest_foe(goal) if alone > 6.0 else goal
		if not _busy() or alone > 6.0:
			var door := _door_ahead()
			if door:
				await _open(door)
				continue
			var left := _left(_bot.goal)
			still += 1.0 / 60.0
			if left < best - 0.3 or left > best + 10.0:      # nearer, or fallen from somewhere: then all of the way is before it again
				best = left
				still = 0.0
			if still > 3.0 and await _climb_out(_bot.goal, title):
				still = 0.0
				best = INF
		else:
			still = 0.0
			best = INF
		if still > patience or seconds > 300.0:
			_help(goal, title)
			break
	_bot.goal = Vector3.INF

## Metres still to walk, along the path when there is one.
func _left(goal: Vector3) -> float:
	var path := (_bot as Walker).way_to(goal) if _bot is Walker else Walker.path(_player, goal)
	var sum := 0.0
	for i in range(1, path.size()):
		sum += path[i].distance_to(path[i - 1])
	return sum + (path[-1].distance_to(goal) if path else _player.global_position.distance_to(goal))

## Fell or was driven down a ladder hole in a fight: enemies' paths know no ladders, so find the one that leads back.
func _climb_out(goal: Vector3, title: String) -> bool:
	if _reach(_player.global_position, goal):
		return false
	for ladder: Ladder in _level.find_children("*", "Ladder", true, false):
		var foot := ladder.global_position + ladder.global_basis.z * 0.9
		var top := ladder.global_position - ladder.global_basis.z * 1.4 + Vector3.UP * (ladder.size.y - 0.5)
		if absf(foot.y - _player.global_position.y) < 4.0 and _reach(_player.global_position, foot) and _reach(top, goal):
			_say("   back up %s" % ladder.name)
			_climbs_out = true
			await _up(top, ladder, title)
			_climbs_out = false
			return true
	return false

func _reach(from: Vector3, to: Vector3) -> bool:
	var route := Walker.path(_player, to, from)
	return route.size() > 0 and route[-1].distance_to(to) < 1.6

## What stands against this one.
func _touching() -> Array:
	var ask := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.5
	body.height = 1.5
	ask.shape = body
	ask.transform = Transform3D(Basis(), _player.global_position + Vector3.UP * 0.95)
	ask.collision_mask = _player.collision_mask
	ask.exclude = [_player.get_rid()]
	return _player.get_world_3d().direct_space_state.intersect_shape(ask).map(func(hit: Dictionary) -> String:
		return "/".join(String((hit.collider as Node).get_path()).split("/").slice(-2)))

## Whom the bot has in mind: it goes nowhere else meanwhile.
func _after() -> String:
	var foe := _bot._target
	return "%s at %s, seen %s" % [foe.name, foe.global_position.snapped(Vector3.ONE * 0.1), _bot._known.get(foe)] if is_instance_valid(foe) else "nobody"

func _help(goal: Vector3, title: String) -> void:
	stuck += 1
	_say("STUCK at %s going to '%s' %s, %.1f m left, in combat %s, touching %s, after %s; moved there" % [_here(), title, goal, _left(goal), Game.in_combat(), _touching(), _after()])
	_player.global_position = goal + Vector3.UP * 0.3

func _door_ahead() -> Door:
	for door: Door in _level.find_children("*", "Door", true, false):
		if door.is_open or door.locked() and not (door is JammedDoor and (door as JammedDoor).has_tool() and not door.sealed) or door.automatic:
			continue
		var to := door.global_position - _player.global_position
		if absf(to.y) < 1.5 and Vector2(to.x, to.z).length() < 2.0 and to.normalized().dot(_bot._way().normalized()) > 0.3:
			return door
	return null

func _open(door: Door) -> void:
	_hands(false)
	var side := signf(door.to_local(_player.global_position).z)
	var handle := door.to_global(Vector3(0, 1.15, side * (door.size.z * 0.5 + 0.12)))
	if not await _press(handle, func() -> bool: return door.is_open, door._handles[0].hold_time):
		_say("could not open %s from %s" % [door.name, _here()])
		stuck += 1
		door.open()
	for i in int(door.open_time * 60.0) + 6:
		await _tick()
	_hands(true)

## Look at a point and hold the button until `done`. False after six seconds.
func _press(point: Vector3, done: Callable, hold: float) -> bool:
	var time := 0.0
	_pressed = 0.0
	while time < 6.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		if done.call():
			_bot._key("use", false)
			return true
		_look(point)
		var on := is_instance_valid(_player.interact.target) and fmod(time, hold + 0.7) < hold + 0.35
		_bot._key("use", on)
	_bot._key("use", false)
	return false

## Which way round it turns to something behind it.
var _round := 0.0

func _look(point: Vector3) -> void:
	var to := point - _player.view.aim_origin()
	var yaw := wrapf(atan2(-to.x, -to.z) - _player.view.yaw, -PI, PI)
	# A turn shows only a tick after the next one is asked for. Taking the shorter way round each time, it could swing to and
	# fro with its back to the thing for ever, so it stays with one way until the thing is well to one side.
	if absf(yaw) < 2.4:
		_round = 0.0
	else:
		_round = _round if _round else signf(yaw)
		yaw = _round * absf(yaw)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length()) - _player.view.pitch
	_bot._turn(Vector2(-yaw, -pitch).limit_length(6.0) * 0.18)

func _use(s: Array) -> void:
	var node := _find(s[3])
	if not node:
		stuck += 1
		_say("nothing called %s" % s[3])
		return
	var at: Vector3 = s[2]
	if at == Vector3.INF:
		at = NavigationServer3D.map_get_closest_point(_player.get_world_3d().navigation_map, node.global_position - Vector3.UP * 0.6)
	while not dead:
		await _walk(at, s[0], 1.1)
		_hands(false)
		var point: Vector3 = node.call("use_point") if node.has_method(&"use_point") else node.global_position
		var flag := StringName(str(node.get("flag"))) if s[1] == "use" else &""
		var spent := [false]
		var id := node.get_instance_id()
		if node is Interactable:
			(node as Interactable).used.connect(func(_p: Player) -> void: spent[0] = true, CONNECT_ONE_SHOT)
		var done := func() -> bool: return bool(Game.flag(flag)) if flag else (spent[0] or not is_instance_id_valid(id) or not (instance_from_id(id) as Node).is_inside_tree())
		var good: bool = await _press(point, done, float(node.get("hold_time")) if node.get("hold_time") != null else 0.0)
		if good:
			break
		if not _busy():
			stuck += 1
			_say("could not use %s from %s, prompt '%s'" % [s[3], _here(), _player.interact._text])
			# The way a press goes, which for the guest is through the host, and the host may say no
			if is_instance_valid(node) and node is Interactable:
				_player.interact._use(node)
				for i in 120:
					if done.call():
						break
					await _tick()
			break
	_hands(true)

func _leap(from: Vector3, to: Vector3, title: String) -> void:
	await _walk(from, title, 0.8)
	_hands(false)
	var time := 0.0
	var tries := 0
	while time < 25.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		_look(to + Vector3.UP * 1.2)
		_bot._key("forward", true)
		_bot._key("sprint", true)
		var gone := (_player.global_position - from).dot((to - from).normalized())
		if _player.is_on_floor() and not _bot._tap.has("jump") and not _floor_ahead(to - from):
			tries += 1
			_bot.tap("jump", 0.4)
		for key: String in _bot._tap.keys():
			_bot._tap[key] -= 1.0 / 60.0
			if _bot._tap[key] <= 0.0:
				_bot._tap.erase(key)
				_bot._key(key, false)
		if trace and fmod(time, 0.15) < 1.0 / 60.0 and time < 5.0:
			_say("   leap: %.1f m on, %s, %.1f m/s, %d jumps" % [gone, _player.global_position.snapped(Vector3.ONE * 0.01), _player.velocity.length(), tries])
		if _player.global_position.distance_to(to) < 2.0:
			break
	_hands(true)
	if time >= 25.0:
		_help(to, title)
	else:
		_say("   over the gap in %d jumps" % tries)

func _floor_ahead(way: Vector3) -> bool:
	# Two feelers, so a crack between boards is not taken for the edge
	for reach: float in [0.6, 1.3]:
		var at := _player.global_position + (way * Vector3(1, 0, 1)).normalized() * reach + Vector3.UP * 0.4
		if _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 1.4, Layers.WORLD)):
			return true
	return false

func _down(edge: Vector3, ladder: Ladder, title: String) -> void:
	await _walk(edge, title, 0.4)
	# Off the rungs as well: whoever still hangs there and walks on, climbs up again
	await _climb(ladder, func() -> bool: return _player.global_position.y < ladder.global_position.y + 0.5 and _player.motor.mode != PlayerMotor.Mode.LADDER and _player.is_on_floor(), title, ladder.global_position, true)

func _up(near: Vector3, ladder: Ladder, title: String) -> void:
	await _walk(ladder.global_position + ladder.global_basis.z * 0.9, title, 0.9)
	await _climb(ladder, func() -> bool: return _player.global_position.y > near.y - 0.1 and _player.is_on_floor() and (ladder.global_position - _player.global_position).dot(ladder.global_basis.z) > 0.4, title, near, false)

func _climb(ladder: Ladder, done: Callable, title: String, after: Vector3, down: bool) -> void:
	_hands(false)
	var time := 0.0
	while time < 15.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		if done.call():
			break
		var on := OnLadders.press(_player, ladder)
		if not on:
			# Step nearer until the button is offered
			_look(ladder.line(_player.global_position.y - ladder.global_position.y + 1.0))
		_bot._key("back", on and down)
		_bot._key("forward", on and not down or not on and _player.interact.target != ladder and _player.is_on_floor() \
				and (_player.global_position - ladder.line(0.0)).slide(Vector3.UP).length() > 1.0)
		if trace and fmod(time, 1.0) < 1.0 / 60.0:
			_say("   ladder %s at %s" % ["on" if on else "off", _here()])
	Input.action_release(&"interact")
	_hands(true)
	if time >= 15.0:
		_help(after, title)

func _puzzle(room: PuzzleRoom, title: String) -> void:
	await _walk(room.to_global(Vector3(0, 0, 1.2)), title, 0.6)
	for door: Door in _level.find_children("*", "Door", true, false):
		if not door.is_open and door.global_position.distance_to(room.global_position) < 2.0:
			await _open(door)
	var deep := -2.0 if room.built() else 1.2 - room.size.z
	await _straight(room, deep, title)
	if not room.built():
		var switch: Switch = room.get_node("Switch")
		_hands(false)
		if not await _press(switch.use_point(), func() -> bool: return switch.is_on, switch.hold_time):
			stuck += 1
			_say("could not throw the stand-in for %s" % room.id)
	else:
		var scene := room.get_child(0)
		if slow > 0.0 and scene is Post1Puzzle:
			await _strike_slowly(scene)
		elif scene.has_method("solve"):
			scene.call("solve")
		# It turns one piece at a time
		for i in 3600:
			if Game.flag(StringName("puzzle_" + room.id)):
				break
			await _tick()
	if not Game.flag(StringName("puzzle_" + room.id)):
		stuck += 1
		_say("%s would not be solved; flag granted" % room.id)
		Game.set_flag(StringName("puzzle_" + room.id))
	await _straight(room, 1.2, title)
	_hands(true)

## The phrase of the first post: look at a tongue, press the key once, and take one's time over the next.
func _strike_slowly(post: Post1Puzzle) -> void:
	_hands(false)
	var struck: Array[StringName] = []
	post.instrument.played.connect(func(note: StringName) -> void: struck.append(note))
	for note: StringName in Phrases.notes(Post1Puzzle.WORD):
		var tongue: PuzzlePiece = post.instrument.keys[note]
		var before := struck.size()
		var time := 0.0
		while struck.size() == before and time < 8.0:
			_look(tongue.global_transform * tongue.box.get_center())
			_bot._key("use", _player.interact.target == tongue and fmod(time, 0.5) < 0.1)
			await _tick()
			time += 1.0 / 60.0
		_bot._key("use", false)
		for i in int(slow * 60.0):
			await _tick()
	_say("struck %s, %.1f s apart; the wall has had %d" % [struck, slow, post.reached])

## Along the middle of a puzzle room, where there is no navigation mesh on purpose.
func _straight(room: PuzzleRoom, z: float, title: String) -> void:
	_hands(false)
	var time := 0.0
	var way := signf(z - room.to_local(_player.global_position).z)
	while time < 10.0 and not dead and (z - room.to_local(_player.global_position).z) * way > 0.2:
		await _tick()
		time += 1.0 / 60.0
		_look(room.to_global(Vector3(0, 0, z + way * 2.0)) + Vector3.UP * 1.6)
		_bot._key("forward", time > 0.6)
	_bot.release_all()
	if time >= 10.0:
		_help(room.to_global(Vector3(0, 0, z)), title)

func _clear(post: Vector3, zone: EncounterZone, title: String) -> void:
	await _walk(post, title, 2.5)
	var time := 0.0
	var idle := 0.0
	while not zone.done and time < 240.0 and not dead:
		await _tick()
		time += 1.0 / 60.0
		idle += 1.0 / 60.0
		if zone.running or Story.in_cutscene:
			idle = 0.0
			_bot.goal = Vector3.INF if is_instance_valid(_bot._target) else _nearest_foe(post)
		elif time > 20.0 and idle > 3.0:
			break
	if not zone.done and not dead:
		stuck += 1
		_say("%s was not won: running %s after %.0f s" % [zone.name, zone.running, time])

func _nearest_foe(otherwise: Vector3) -> Vector3:
	var best := otherwise
	var gap := INF
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.is_hunting() and e.global_position.distance_to(_player.global_position) < gap:
			gap = e.global_position.distance_to(_player.global_position)
			best = e.global_position
	return best

func _find(title: String) -> Node:
	return _level.find_child(title, true, false)

func _here() -> Vector3:
	return _player.global_position.snapped(Vector3.ONE * 0.1)

func _state() -> String:
	if not is_instance_valid(_player):
		return "on the way to the next level"
	var foes := get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive and e.is_hunting()).map(func(e: Enemy) -> String: return "%s%s" % [e.id, e.global_position.snapped(Vector3.ONE * 0.1)])
	return "hp %d, rivets %d+%d, %s%s" % [_player.health, _player.arsenal.loaded(&"rivet_gun"), Game.loadout.reserve.get("rivets", 0), _here(), " hunted by %s" % [foes] if foes else ""]

func _say(text: String) -> void:
	print("WALK %5.0fs %s" % [clock, text])

func _note_health(v: float) -> void:
	if trace and v < _last - 1.0:
		var by: Enemy
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive and (not by or e.global_position.distance_to(_player.global_position) < by.global_position.distance_to(_player.global_position)):
				by = e
		var to := (by.global_position - _player.global_position) * Vector3(1, 0, 1) if by else Vector3.FORWARD
		_say("   hit for %d, %d left; nearest %s %.1f m off, %d degrees from straight ahead" % [_last - v, v, by.id if by else &"none", to.length(), rad_to_deg((_player.view.forward() * Vector3(1, 0, 1)).angle_to(to))])
	hurt += maxf(_last - v, 0.0)
	_last = v
