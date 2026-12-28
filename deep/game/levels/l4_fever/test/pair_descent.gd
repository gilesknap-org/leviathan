extends "res://levels/l4_fever/test/pair_fever.gd"
# Two games take the Fever together, from the rope to the tear, with keys and mouse only: the wardens, the garden, the ride, the
# nerve, the siege, the bore.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l4_fever/test/pair_descent.gd delay=40 loss=2 most=1800 rooms=down
#     [+calm][+swap][+seed3][+tries9][+from5][+to9][+trace]   calm: neither can be hurt; swap: each does what the other did; to: that step is the last;
#     from: begins there, in the Engine only with what comes before it done

const PETAL := Vector3(-74.8, 17.3, 3.1)
const DESCENT := [
	["the rope", "do", Vector3(-13, 13.5, 121), "_off_the_rope"],
	["the court", "until", Vector3(0, 9.5, 74), "", &"warden_truce"],
	["the balcony", "until", Vector3(0, 9.5, 27), "", &"l4_hub"],
	["hall floor", "go", Vector3(6, 0, 12), ""],
	["relay", "go", Vector3(35, 0, 20), ""],
	["garden floor", "go", Vector3(-60, -1, 6), ""],
	["garden shelf", "go", Vector3(-50, 10.5, 2), ""],
	["third petal", "go", PETAL, ""],
	["garden gap", "do", BEYOND, "_over_the_gap"],
	["garden top", "do", Vector3(-59, 26, 16.8), "_burn_out", "GardenNode"],
	["the slide", "go", Vector3(-19, 9.6, 21), ""],
	["the dock", "do", Vector3(49, -2.9, 9), "_ride_down"],
	["the basin", "do", Vector3(20.5, -5.2, -62), "_burn_out", "CanalNode"],
	["hall again", "go", Vector3(18, 0, -18), ""],
	["nursery", "go", Vector3(-30, -15, -58), ""],
	["the nerve itself", "do", Vector3(-41, -14.2, -87.6), "_calm_it"],
	["the siege", "until", Vector3(12, 0, 13), "", &"l4_gate"],
	["the wound", "until", Vector3(4, 0, -56), "", &"l4_bore"],
	["bore 1", "go", Vector3(6.5, -1.2, -94), ""],
	["bore 2", "go", Vector3(-3, -3.8, -145), ""],
	["bore 3", "go", Vector3(-4, -7, -212), ""],
	["the tear", "go", Vector3(3.5, -6.8, -228.4), ""],
	["the end", "do", Vector3(21, -6.5, -234.5), "_way_out"],
]
## Where each save takes the walk up again.
const PICK_UP := {AfterTruce = 2, HallFloor = 3, RelaySave = 5, GardenDoor = 5, DockSave = 11, BasinSave = 12, NurseryDoor = 14, NerveSave = 15,
	Solved = 16, BoreMouth = 17, BoreSave = 18, BoreSave2 = 19}

## The walker of level 1, on this rougher ground, and it can keep to a raft or wade.
class Rider extends Walker:
	var raft: Node3D
	var wade := Vector3.INF
	var _hop := 0.0

	func _reached(at: Vector3) -> bool:
		var off := at - player.global_position
		return Vector2(off.x, off.z).length() < 0.6 and absf(off.y) < 1.6

	## Hunted, with nobody in view: a person turns their head to whatever comes.
	func _look_around(delta: float) -> void:
		super(delta)
		stare = Vector3.INF
		if is_instance_valid(_target) or not Game.in_combat():
			return
		var near := 40.0
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			var gap := e.global_position.distance_to(player.global_position)
			if e.alive and gap < near and e.is_hunting() and e.hostile_to_player():
				near = gap
				stare = e.aim_point()

	func _move(delta: float) -> void:
		if not is_instance_valid(raft) and wade == Vector3.INF:
			# Something it knows of but cannot see is no reason to walk into a wall towards it
			var was := _target
			if is_instance_valid(_target) and not _known.get(_target, {}).get("clear", false):
				_target = null
			super(delta)
			_target = was
			return
		var off := _way()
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

	func _way() -> Vector3:
		if is_instance_valid(raft) or wade != Vector3.INF:
			return ((raft.global_position if is_instance_valid(raft) else wade) - player.global_position) * Vector3(1, 0, 1)
		return super()

var first_step := 0
var last_step := 99
var _afloat := false

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var words := args[2].split("+")
	swapped = int("swap" in words)
	trace = "trace" in words
	calm = "calm" in words
	for w in words:
		if w.begins_with("seed"):
			number = int(w.trim_prefix("seed"))
		elif w.begins_with("tries"):
			most_retries = int(w.trim_prefix("tries"))
		elif w.begins_with("from"):
			first_step = int(w.trim_prefix("from"))
		elif w.begins_with("to"):
			last_step = int(w.trim_prefix("to"))
	seed(number * 2 + int(host))
	Settings.volatile = true
	steps = _route().duplicate()
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_they_bring()
		Game.start_level(_chapter())
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	if not _good(await _until(func() -> bool: return _both() and Game.level_id == _chapter() and Coop.tale.begun() and not Story.in_cutscene, 160.0), "both are in %s" % _chapter()):
		return
	Game.entering.connect(func(_id: StringName) -> void: dead = true)
	Game.checkpoint_reached.connect(func() -> void:
		if Game.checkpoint_id and not reached.has(Game.checkpoint_id):
			reached[Game.checkpoint_id] = _pick_up().get(Game.checkpoint_id.get_file(), at_step)
		if is_instance_valid(_player):
			_say("saved %s, %s" % [Game.checkpoint_id, _state()]))
	Story.cutscene_started.connect(func(id: StringName) -> void: _say("cutscene %s" % id))
	Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void: _say("flag %s" % id))
	_take_over()
	reached = {"": 0}
	for i in 60:
		await get_tree().physics_frame
	if first_step:
		at_step = first_step
		_player.global_position = _land(steps[first_step - 1][2] + Vector3(0.6 if host else -0.6, 0.6, 0))
	await _meet("start")
	await _all_steps(last_step)

func _chapter() -> StringName:
	return &"l4_fever"

func _route() -> Array:
	return DESCENT

func _pick_up() -> Dictionary:
	return PICK_UP

## About what somebody has left who comes down from Topside.
func _what_they_bring() -> void:
	_what_station_nine_gave()
	Game.flags[&"revealed"] = true
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], current = "rivet_gun", loaded = {rivet_gun = 12, breacher = 2, arc_lance = 100},
		reserve = {rivets = 36, shells = 8}, injectors = 2, flares = 2})

func _make_bot() -> Bot:
	return Rider.new()

## Where the walk goes on from a save: the hall saves again and again, however much is done by then.
func _on_from(save: String) -> int:
	var next: int = PICK_UP.get(save, reached.get(Game.checkpoint_id, 0))
	var done := {l4_garden = 11, l4_canal = 13, l4_nursery = 16, l4_gate = 17}
	for flag: String in done:
		if Game.flag(StringName(flag)):
			next = maxi(next, done[flag])
	return next

## Six times down in one place, and it is walked unhurt, so that what comes after it is seen too. The walk has failed all the same.
func _whole_step(i: int) -> void:
	var mercy: bool = retries_in.get(steps[i][0], 0) >= 6
	_player.invulnerable = calm or mercy
	if mercy:
		_good(false, "'%s' can be got through: both fell there %d times, and go on unhurt" % [steps[i][0], retries_in[steps[i][0]]])
	await super(i)

func _take_over() -> void:
	super()
	if host and _chapter() == &"l4_fever" and Game.checkpoint_id and at_step > 0:
		reached[Game.checkpoint_id] = _on_from(Game.checkpoint_id.get_file())
	_bot.free()
	_bot = _make_bot()
	_bot.setup(_player, &"competent", number * 2 + int(host) + retries * 10)
	add_child(_bot)
	_bot.set_physics_process(false)
	_afloat = false

func _behind_glass(_at: Vector3) -> bool:
	return false

func _step(s: Array) -> void:
	if s[1] == "until":
		await _walk(s[2], s[0], 2.4)
		await _stay_until(s[2], func() -> bool: return bool(Game.flag(s[4])), s[4], 300.0)
	else:
		await super(s)

## In a fight nobody is stuck yet: `_walk` goes on, and to a place that is to be held `_stay_until`.
func _help(goal: Vector3, title: String) -> void:
	_fighting_on = (Game.in_combat() or Game.calm_for() < 10.0) and _fought < 4
	if _fighting_on:
		_fought += 1
		_say("   still fighting on the way to %s, at %s; %s" % [title, _here(), _fights()])
		return
	super(goal, title)

var _fought := 0
var _fighting_on := false

func _carry(goal: Vector3, title: String) -> void:
	super._help(goal, title)

## Hold a place, and fight whatever comes, until something has happened.
func _stay_until(post: Vector3, done: Callable, what: String, longest: float) -> bool:
	_hands(true)
	var time := 0.0
	var alone := 0.0
	while not done.call() and not dead:
		await _tick()
		if Story.in_cutscene:
			continue
		time += 1.0 / 60.0
		alone = 0.0 if is_instance_valid(_bot._target) else alone + 1.0 / 60.0
		_bot.goal = _nearest_foe(post) if Game.in_combat() and alone > 6.0 else post if _player.global_position.distance_to(post) > 5.0 else Vector3.INF
		if time > longest:
			stuck += 1
			_say("STUCK waiting for %s at %s; %s; %s" % [what, _here(), _state(), _fights()])
			break
	_bot.goal = Vector3.INF
	return done.call()

## What is still going on, and who is left of it.
func _fights() -> String:
	var out := PackedStringArray()
	for zone: EncounterZone in _level.find_children("*", "EncounterZone", true, false):
		if zone.running:
			out.append("%s wave %d, %d left: %s" % [zone.name, zone.wave, zone.remaining(), zone._alive.map(func(e: Enemy) -> String: return "%s%s" % [e.id, e.global_position.snapped(Vector3.ONE)])])
	return "; ".join(out) if out else "no fight"

func _the_end() -> void:
	(_level.hud._open as Summary)._go_on()
	var list := Game.chapters()
	var next: StringName = list[mini(Game.level_index(_chapter()) + 1, list.size() - 1)].id
	_good(await _until(func() -> bool: return _both() and Game.level_id == next, 120.0), "both go on to %s: %s" % [next, Game.level_id])
	_note("gone on")
	await _until(func() -> bool: return _noted("gone on"), 30.0)

# ---- jumps -------------------------------------------------------------

func _off_the_rope(s: Array) -> void:
	# One after the other, or they stand in each other's way
	if not _my_turn():
		await _ticks_until(func() -> bool: return _noted("off the rope"), 40.0)
	_good(await _spring(s[2], 1.2), "down from the rope")
	_note("off the rope")

const BEYOND := Vector3(-72.4, 19.4, 9.0)

func _over_the_gap(s: Array) -> void:
	if not _my_turn():
		await _ticks_until(func() -> bool: return _noted("over the gap"), 90.0)
	var over := await _jump_the_gap()
	_note("over the gap")
	if not over:
		_carry(s[2], s[0])

func _jump_the_gap() -> bool:
	for i in 4:
		if _player.global_position.distance_to(PETAL) > 2.0:
			await _walk(PETAL, "third petal", 1.6)
		if await _spring(BEYOND, 1.2):
			return true
		_say("   fell at the gap, once more")
	return false

## The garden's top is over a gap, of which the map of the ways knows nothing: whoever has fallen from it comes up by the petals again.
func _walk(goal: Vector3, title: String, within := REACH) -> void:
	if _chapter() != &"l4_fever" or goal.x > -45.0 or goal.y < 18.3:
		_fought = 0
		_fighting_on = true
		while _fighting_on and not dead:
			_fighting_on = false
			await super(goal, title, within)
			if steps[at_step][1] == "until":
				break
		return
	for i in 8:
		if _player.global_position.y < 17.0:
			_say("   up again by the petals, from %s" % _here())
			if not await _jump_the_gap():
				break
		if await _try_walk(goal, 25.0, within):
			return
	_carry(goal, title)

## Run at it, jump where the floor ends, and hold on until there is floor again. False if it went wrong.
func _spring(to: Vector3, within: float) -> bool:
	var rises := to.y > _player.global_position.y - 3.0
	_hands(false)
	await _ticks_until(func() -> bool:
		_look(Vector3(to.x, _player.view.aim_origin().y, to.z))
		return false, 1.2)
	var time := 0.0
	var still := 0.0
	while time < 9.0 and not (rises and _player.motor.on_ground and _player.global_position.y < to.y - 5.0):
		_look(Vector3(to.x, _player.view.aim_origin().y, to.z))
		_bot._key("forward", true)
		_bot._key("sprint", to.y > _player.global_position.y - 3.0)
		still = still + 1.0 / 60.0 if _player.velocity.length() < 0.2 and _player.motor.on_ground else 0.0
		if _player.motor.on_ground and to.y > _player.global_position.y - 3.0 and not _floor_before(to) or still > 1.0:
			still = 0.0
			await _hop()
			time += 0.1
		await _tick()
		time += 1.0 / 60.0
		if ((_player.global_position - to) * Vector3(1, 0, 1)).length() < within and _player.motor.on_ground and absf(_player.global_position.y - to.y) < 2.0:
			_hands(true)
			return true
	_hands(true)
	var off := _player.global_position - to
	return (off * Vector3(1, 0, 1)).length() < 3.0 and absf(off.y) < 3.0

func _floor_before(to: Vector3) -> bool:
	var ahead := _player.global_position + ((to - _player.global_position) * Vector3(1, 0, 1)).normalized() * 0.5 + Vector3.UP * 0.5
	return not _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.6, Layers.WORLD)).is_empty()

func _hop() -> void:
	_bot._key("jump", true)
	for i in 4:
		await _tick()
	_bot._key("jump", false)

# ---- the nodes ---------------------------------------------------------

func _burn_out(s: Array) -> void:
	var n := _find(s[4]) as FeverNode
	var stand: Vector3 = s[2]
	await _walk(stand, s[0], 2.4)
	# Each begins at another end of them
	var given_up := {}
	while not Game.flag(n.flag) and n.left() > 0 and stuck < 12:
		if _player.global_position.y < stand.y - 6.0:
			await _walk(stand, s[0], 2.4)
		var left := n._mine().filter(func(f: FeverFeeder) -> bool: return not given_up.has(f.get_instance_id()))
		if left.is_empty():
			# The other one may still have them
			if not await _stay_until(stand, func() -> bool: return n.left() == 0, "the feeders of %s" % n.name, 90.0):
				return
			break
		left.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
		var f: FeverFeeder = left[0 if _my_turn() else -1]
		if not await _shoot_feeder(f, stand) and is_instance_valid(f) and f.health > 0.0:
			given_up[f.get_instance_id()] = true
	if Game.flag(n.flag):
		return
	await _ticks_until(func() -> bool: return n.is_open, 5.0)
	var ring := n.sinew._ring
	var way := ((n.global_position - ring.global_position) * Vector3(1, 0, 1)).normalized()
	var post := _land(ring.global_position - Vector3.UP * NodeSinew.HIGH + way * 0.95 if _my_turn() else n.global_position - way * 2.1 + Vector3.UP * 0.4)
	var burnt := func() -> bool: return bool(Game.flag(n.flag))
	var busy := func() -> bool: return burnt.call() or Game.in_combat() and _foes_near(_player) > 0 or _player.global_position.distance_to(post) > 2.0
	var from := clock
	while not burnt.call() and clock - from < 300.0:
		await _walk(post, "the ring of %s" % n.name if _my_turn() else String(n.name), 0.7)
		_hands(false)
		if _my_turn():
			await _grip(ring, busy, 40.0)
		else:
			await _ticks_until(func() -> bool: return n.sinew.spread > 0.9 or busy.call(), 40.0)
			await _press_long(n._use.global_position, func() -> bool: return busy.call() or n.sinew.spread < 0.1, 9.0)
		_bot._key("use", false)
		_hands(true)
		await _tick()
	if not _good(burnt.call(), "%s is burnt out, one at the ring and one at the node: open %s, spread %.2f, %s" % [n.name, n.is_open, n.sinew.spread, _here()]):
		stuck += 1

func _seen_from(eye: Vector3, at: Vector3, f: FeverFeeder) -> bool:
	var ray := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, at, Layers.WORLD))
	return not ray or ray.collider == f

## Walk there, and say whether it worked, without help.
func _try_walk(to: Vector3, longest: float, within := 1.2) -> bool:
	_hands(true)
	var time := 0.0
	var gap := func() -> float: return ((_player.global_position - to) * Vector3(1, 0.5, 1)).length()
	var fallen := minf(_player.global_position.y, to.y) - 5.0
	while time < longest and (gap.call() > within or Game.in_combat()) and not (_player.motor.on_ground and _player.global_position.y < fallen):
		_bot.goal = to
		await _tick()
		time += (0.35 if Game.in_combat() else 1.0) / 60.0
	_bot.goal = Vector3.INF
	return gap.call() < within + 0.4

## Find a place on the floor round here from which it can be seen, go there and shoot it.
func _shoot_feeder(f: FeverFeeder, stand: Vector3) -> bool:
	var at := f.global_position + f.global_basis.y * f.radius
	var map := _player.get_world_3d().navigation_map
	var tried: Array[Vector3] = []
	for go in 12:
		if not is_instance_valid(f) or f.health <= 0.0:
			return true
		if _seen_from(_player.view.aim_origin(), at, f) and _player.global_position.distance_to(at) < 32.0:
			break
		var from := Vector3.INF
		for i in 200:
			var q := NavigationServer3D.map_get_closest_point(map, stand + Vector3(randf_range(-20, 20), randf_range(-26, 6), randf_range(-20, 20)))
			var gap := q.distance_to(_player.global_position)
			if q.distance_to(at) < 32.0 and (from == Vector3.INF or gap < from.distance_to(_player.global_position)) \
					and tried.all(func(t: Vector3) -> bool: return t.distance_to(q) > 2.5) and _seen_from(q + Vector3.UP * 1.6, at, f) and _reach(_player.global_position, q):
				from = q
		if from == Vector3.INF:
			break
		tried.append(from)
		await _try_walk(from, 40.0)
	var shots := 0
	var from_ := clock
	while is_instance_valid(f) and f.health > 0.0 and shots < 25 and clock - from_ < 120.0:
		var rivets: int = _player.arsenal.loaded(&"rivet_gun") + Game.loadout.reserve.get("rivets", 0)
		var shells: int = _player.arsenal.loaded(&"breacher") + Game.loadout.reserve.get("shells", 0)
		if Game.in_combat() and _foes_near(_player) > 0:
			_hands(true)
			await _tick()
			continue
		if rivets + shells == 0:
			_say("   nothing left to shoot with, %s" % _state())
			_hands(true)
			await _stay_until(stand, func() -> bool: return Game.loadout.reserve.get("rivets", 0) > 0 or not is_instance_valid(f), "rivets", 30.0)
			await _gather()
			return false
		_hands(false)
		if not _seen_from(_player.view.aim_origin(), at, f):
			break
		var gun := &"rivet_gun" if rivets > 0 else &"breacher"
		if _player.arsenal.current != gun:
			await _tap_key(KEY_2 if gun == &"rivet_gun" else KEY_3)
			await _secs(1.0)
		await _ticks_until(func() -> bool:
			_look(at)
			return (at - _player.view.aim_origin()).angle_to(_player.view.forward()) < 0.01, 2.0)
		_bot._mouse(MOUSE_BUTTON_LEFT, true)
		await _tick()
		await _tick()
		_bot._mouse(MOUSE_BUTTON_LEFT, false)
		shots += 1
		await _secs(0.3)
		if _player.arsenal.loaded() == 0:
			await _tap_key(KEY_R)
			await _secs(2.2)
	_hands(true)
	var ok := not is_instance_valid(f) or f.health <= 0.0
	_say("   a feeder %s after %d shots from %s, %d places tried" % ["gone" if ok else "HOLDS", shots, _here(), tried.size()])
	return ok

# ---- the ride ----------------------------------------------------------

func _aboard(c: Node3D) -> bool:
	var off := _player.global_position - c.global_position
	return Vector2(off.x, off.z).length() < 2.4 and off.y > -0.2 and off.y < 1.6 and _player.motor.on_ground

func _ride_down(s: Array) -> void:
	var canal := _find("Canal") as FeverCanal
	await _walk(s[2], s[0], 1.6)
	await _meet("at the dock")
	var dock := canal.at("spring", canal.dock_at)[0]
	var rider := _bot as Rider
	# One that has come to rest there: the guest sees only where they are
	var was := {}
	var resting := func() -> FeverClot:
		for c in canal.rafts:
			var here := c.global_position
			var stays: bool = was.has(c) and (was[c] as Vector3).distance_to(here) < 0.02
			was[c] = here
			if stays and here.distance_to(dock) < 2.5:
				return c
		return null
	_hands(true)
	var clot: Array[FeverClot] = [null]
	if not _good(await _ticks_until(func() -> bool:
		if Engine.get_physics_frames() % 6 == 0:
			clot[0] = resting.call()
		return clot[0] != null, 60.0), "a clot comes to the dock"):
		stuck += 1
		return
	_afloat = true
	rider.raft = clot[0]
	var off := 0.0
	var falls := 0
	var together := 0.0
	var time := 0.0
	while time < 260.0 and _player.global_position.distance_to(canal.basin) > 13.0:
		await _tick()
		time += 1.0 / 60.0
		if is_instance_valid(_pal()) and _pal().global_position.distance_to(_player.global_position) < 5.0:
			together += 1.0 / 60.0
		if is_instance_valid(rider.raft) and _aboard(rider.raft):
			off = 0.0
			continue
		# Knocked off: on to the next one within reach, or wade with the stream
		off += 1.0 / 60.0
		if off < 4.0 or fmod(off, 0.5) > 1.0 / 60.0:
			continue
		if off < 4.1:
			falls += 1
			_say("   off the raft at %s" % _here())
		rider.raft = null
		rider.wade = Vector3.INF
		for r in canal.rafts:
			if r.global_position.distance_to(_player.global_position) < 6.0:
				rider.raft = r
		var near := INF
		for id: String in canal.paths:
			for k in range(0, int(canal.length(id)) - 4, 2):
				var d := canal.at(id, k)[0].distance_to(_player.global_position)
				if d < near:
					near = d
					rider.wade = canal.at(id, k + 5.0)[0]
	rider.raft = null
	rider.wade = Vector3.INF
	_afloat = false
	_say("   ridden for %.0f s, %.0f of them side by side, off it %d times" % [time, together, falls])
	if time >= 260.0:
		_carry(Vector3(28, -5.2, -48.6), "the ride")
		return
	await _walk(Vector3(28, -5.2, -48.6), "ashore", 2.4)

## In the canal there are no paths: straight to them, through the water.
func _help_up() -> void:
	if not _afloat:
		await super()
		return
	helping = true
	var rider := _bot as Rider
	var raft := rider.raft
	var wade := rider.wade
	var time := 0.0
	while is_instance_valid(_pal()) and _pal().down and not (_player as CoopPlayer).down and not dead and time < 40.0:
		var near := _player.global_position.distance_to(_pal().global_position) < 2.0
		rider.raft = null
		rider.wade = _pal().global_position
		_bot.set_physics_process(not near)
		if near:
			if time > 0.0 and not _bot.is_physics_processing():
				_bot._key("forward", false)
				_bot._key("sprint", false)
			_look(_pal().get_node(^"Help").use_point())
		_bot._key("use", near and is_instance_valid(_player.interact.target))
		await _tick()
		time += 1.0 / 60.0
	_bot.release_all()
	rider.raft = raft
	rider.wade = wade
	_bot.set_physics_process(true)
	helping = false

# ---- the nerve ---------------------------------------------------------

## Four taps by hand, `gap` apart, each at the skin of whoever `sides` names. Both count from the same moment.
func _tap_in_turn(p: RhythmPuzzle, turn: String, gap: float, sides: Array, side: int) -> void:
	var skin := p._sides[side]
	var theirs: Variant = await _swap("tap " + turn, Coop.clock())
	if theirs == null:
		return
	var from := maxf(theirs, Coop.clock()) + 0.8
	for i in sides.size():
		await _ticks_until(func() -> bool:
			_look(skin.use_point())
			return Coop.clock() >= from + i * gap, 9.0)
		if sides[i] == side:
			_bot._key("use", true)
			for k in 4:
				await _tick()
			_bot._key("use", false)

func _calm_it(s: Array) -> void:
	if Game.flag(&"puzzle_rhythm"):
		return
	await _walk(s[2], s[0], 1.6)
	var room := _find("Puzzle_rhythm") as PuzzleRoom
	if not _good(await _until(func() -> bool: return room.built() and room.get_child(0) is RhythmPuzzle, 20.0), "the room is there"):
		stuck += 1
		return
	var p := room.get_child(0) as RhythmPuzzle
	var side := 0 if _my_turn() else 1
	var skin := p._sides[side]
	var aside := skin.position.x
	var hands := Fingers.new()
	add_child(hands)
	hands.setup(_player, p, false)
	await _meet("at its door")
	if _my_turn():
		await _ticks_until(func() -> bool: return _noted("in with it"), 40.0)
	_hands(false)
	var trouble: Array[String] = []
	for at: Vector3 in [Vector3(0, 0, 1.2), Vector3(0, 0, -1.4), Vector3(aside * 0.5, 0, -2.6), Vector3(aside, 0, skin.position.z + 1.0)]:
		if not await hands.walk(room.to_global(at)):
			trouble.append("cannot walk to %s, at %s" % [at, room.to_local(_player.global_position).snappedf(0.1)])
	_note("in with it")
	await _meet("both at it")
	for turn in 14:
		if p.is_solved:
			break
		var before := p.spacing
		var f := p.first
		await _tap_in_turn(p, "turn %d" % turn, before * 1.38, [f, 1 - f, f, 1 - f], side)
		await _ticks_until(func() -> bool: return p.spacing > before or p.is_solved, 5.0)
		if p.spacing <= before and not p.is_solved:
			trouble.append("turn %d, %.2f s apart, did not calm it; in view %s" % [turn, before * 1.38, _player.interact.target])
			await _secs(3.0)
		await _secs(0.4)
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l4_nursery")), 12.0), "it is well, by hand: %s" % [trouble])
	if not _my_turn():
		await _ticks_until(func() -> bool: return _noted("out of there"), 40.0)
	for at: Vector3 in [Vector3(aside * 0.5, 0, -2.6), Vector3(0, 0, -1.4), Vector3(0, 0, 1.6)]:
		if not await hands.walk(room.to_global(at)):
			trouble.append("cannot walk out by %s, at %s" % [at, room.to_local(_player.global_position).snappedf(0.1)])
	_note("out of there")
	_good(trouble.is_empty(), "nothing went wrong in there: %s" % [trouble])
	hands.queue_free()
	_hands(true)

# ---- the way out -------------------------------------------------------

func _way_out(s: Array) -> void:
	if not _my_turn():
		await _secs(2.0)
	_hands(true)
	_bot.goal = s[2]
	if not _good(await _ticks_until(func() -> bool: return _finished(), 90.0), "both at the way out: it is over, %s" % _here()):
		stuck += 1
	_hands(false)
