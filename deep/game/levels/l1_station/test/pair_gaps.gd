extends "res://levels/l1_station/test/pair_walk.gd"
# What one of two did or saw and the other did not. In two processes, like pair_walk.gd:
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l1_station/test/pair_gaps.gd delay=40 loss=2 most=200 rooms=18-18+calm+late
#   rooms=18-18+calm+late    a guest who takes long to load, and a host who throws the last breaker the moment the picture is there
#   rooms=33-33+calm+late    the same with the lift
#   rooms=18-18+calm+early   the other way round: the guest is there first, and the host's level is not ready to listen
#   rooms=18-18+calm+cards   Tully speaks of the three cards as they come to light, though somebody turns a wheel at once; +wait: nobody does
#   rooms=14-14+calm+drops   what falls from enemies, crates and people lies there for both, goes for both, and for who joins later

## As long as the guest is still loading when the host is not.
const LATE := 12.0
## The host's level is still being drawn for the first time until the guest has tried, and no longer than this.
const EARLY := 40.0

var how := ""
var port := 0
var waits := false

func play(args: PackedStringArray) -> void:
	port = int(args[1])
	for w in args[2].split("+"):
		if w in ["late", "early", "drops", "cards"]:
			how = w
		waits = waits or w == "wait"
	await super(args)

## Not one of the walk's steps: the level is loaded again in the middle of it.
func _all_steps(i: int) -> void:
	_hands(false)
	if how == "drops":
		await _drops()
	elif how == "cards":
		await _cards()
	elif i == 18:
		await _late(_find("BreakerTunnel"), Vector3(-14, -3.95, -46.0))
	else:
		await _late(_find("LiftSwitch"), Vector3(1.9, -23.95, -101.4))
	_say("over, %s" % _state())

func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await _tick()

func _put(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()

# ---- one of them is slow to load ---------------------------------------

func _late(lever: Interactable, at: Vector3) -> void:
	var title := lever.name
	var flag: StringName = lever.get("flag")
	if host:
		(_level.get_node(^"Play/PairValves") as PairValves).valves.done = true
		Game.set_flag(PairValves.SOLVED)
		await _wait(1.0)
		_good(not Game.flag(flag) and Game.save(), "saved with %s still to be pulled" % title)
	await _meet("saved")
	# The guest's machine is busy from here on, and only then turns to the level. Or the host has the level, but it does not listen yet.
	if how == "early":
		if host:
			Game.level_started.connect(_drawn_slowly, CONNECT_ONE_SHOT)
	elif not host:
		Game._busy = true
	_player.invulnerable = false
	_player._die(Hit.make(100000.0, &"test", null, _player.global_position, Vector3.UP))
	if how == "early":
		_good(await _until(func() -> bool: return Game.is_busy(), 30.0), "both down, and the game goes back")
		if not host:
			await _until(func() -> bool: return not Game.is_busy() and is_instance_valid(Game.level), 60.0)
			dead = false
			_take_over()
			lever = _find(title)
			_hands(false)
			await _in_the_gap(lever, at)
			_note("tried")
	elif host:
		_good(await _until(func() -> bool: return Game.is_busy(), 30.0), "both down, and the game goes back")
		_good(await _until(func() -> bool: return not Game.is_busy() and is_instance_valid(Game.level), 60.0) and not Coop.together(), "the host is there, the guest is not")
		dead = false
		_take_over()
		lever = _find(title)
		_hands(false)
		await _in_the_gap(lever, at)
	else:
		await _until(func() -> bool: return not Coop.tale._next.is_empty(), 30.0)
		await get_tree().create_timer(LATE, true, false, true).timeout
		Game._busy = false
		await _until(func() -> bool: return Game.is_busy(), 10.0)
	if not _good(await _until(_both, 60.0), "now both are there"):
		return
	retries += 1
	dead = false
	_take_over()
	_hands(false)
	lever = _find(title)
	await _wait(2.0)
	_good(not get_tree().paused and _player.controlled, "the world goes on, and they have their hands")
	_put(at + Vector3(0.0 if host else 1.0, 0, 0))
	await _meet("both there again")
	if host:
		_good(not lever.get("is_on") or _counts(flag), "a lever that is up has been counted: up %s, counted %s" % [lever.get("is_on"), _counts(flag)])
		if not lever.get("is_on"):
			_good(await _press(lever.use_point(), func() -> bool: return lever.get("is_on"), lever.hold_time), "%s can be pulled now" % title)
	_good(await _ticks_until(func() -> bool: return _counts(flag), 60.0), "and it counts here")
	if flag != &"l1_lift":
		_good(Game.objective.begins_with("Throw the main switch"), "it says '%s'" % Game.objective)
		await _meet("counted")
		await _compare("after %s" % title)
	await _meet("seen")

func _counts(flag: StringName) -> bool:
	return _level.finished if flag == &"l1_lift" else bool(Game.flag(&"l1_breakers"))

func _drawn_slowly(_level_: Level) -> void:
	Game.placing = true
	await _until(func() -> bool: return _noted("tried"), EARLY)
	Game.placing = false

## Before anybody else is there the first one stands at the lever and holds the button, and looks into the menu.
func _in_the_gap(lever: Interactable, at: Vector3) -> void:
	_put(at)
	await _press(lever.use_point(), func() -> bool: return lever.get("is_on"), lever.hold_time)
	_say("alone, the %s %s %s; the world %s" % ["host" if host else "guest", "threw" if lever.get("is_on") else "could not throw", lever.name, "stands" if get_tree().paused else "goes on"])
	if Coop.together():
		_good(false, "the other one was not slow enough for this test")
		return
	await _tap_key(KEY_ESCAPE)
	_good(_level.hud._open != null, "there is a way to the menu while one waits")
	await _tap_key(KEY_ESCAPE)
	_good(await _until(func() -> bool: return _level.hud._open == null, 3.0), "and back")

# ---- what is said in the valve room ------------------------------------

func _cards() -> void:
	var room: PairValves = _level.get_node(^"Play/PairValves")
	var v := room.valves
	var said := []
	Story.line_started.connect(func(id: StringName) -> void:
		if id == &"d1_valves_two":
			said.append([clock, v.open_, v.is_routed]))
	await _meet("before the cards")
	_put(Vector3(v._wheels[0].global_position.x, -3.95, -45.6) if host else Vector3(-13.6, -3.95, -50.4))
	_good(await _ticks_until(func() -> bool: return v.sealed, 10.0), "shut in")
	var from := clock
	if host and not waits:
		_good(await _press(v._wheels[0].use_point(), func() -> bool: return v.open_ & 1 == 1, v._wheels[0].hold_time), "a wheel is turned %.1f s after that" % (clock - from))
	_good(await _ticks_until(func() -> bool: return room.covers.all(func(c: Mover) -> bool: return c.is_open()), 5.0), "the cards and the crest come to light")
	var shown := clock
	if _good(await _ticks_until(func() -> bool: return not said.is_empty(), 6.0), "Tully speaks of the three cards"):
		_good(not said[0][2], "%.1f s after they came to light, wheels %d, before it is solved" % [said[0][0] - shown, said[0][1]])
		_good("Three cards" in Story._captions._text.text, "and it stands on this screen: '%s'" % Story._captions._text.text)
	await _wait(8.0)
	_good(said.size() < 2, "said once")
	await _meet("after the cards")

# ---- what lies about ---------------------------------------------------

func _lying() -> Array:
	var out := _level.find_children("*", "Pickup", true, false).filter(func(p: Pickup) -> bool:
		return p.dropped and p.is_visible_in_tree() and not p.is_queued_for_deletion()).map(func(p: Pickup) -> Array: return [String(p.kind), p.amount, p.global_position.snapped(Vector3.ONE * 0.05)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return str(a) < str(b))
	return out

## Both look at the same moment, and see the same.
func _same(what: String, many: int) -> void:
	await _wait(1.0)
	var mine := _lying()
	var theirs: Variant = await _swap("lying " + what, mine)
	_good(mine.size() == many and mine == theirs, "%s: %d lie here, %s" % [what, mine.size(), "the same for both: %s" % [mine] if mine == theirs else "%s; for the other %s" % [mine, theirs]])

func _fell(at: Vector3, by: Player, hit_kind: StringName) -> void:
	var e: Enemy = (load("res://enemies/skitter.tscn") as PackedScene).instantiate()
	_level.add_child(e)
	e.global_position = at
	await _wait(0.5)
	var hit := Hit.make(9999.0, hit_kind, by, e.aim_point(), Vector3.FORWARD)
	hit.weak = true
	e.take_hit(hit)

func _drops() -> void:
	var mid := Vector3(0, 0.05, -30)
	_put(mid + Vector3(-1.0 if host else 1.0, 0, 4.0))
	await _wait(1.0)
	if not host:
		# Nothing left to shoot with: the next one that this one kills leaves something
		for id: StringName in Game.loadout.loaded:
			Game.loadout.loaded[id] = 0
		for kind: Variant in Game.loadout.reserve:
			Game.loadout.reserve[kind] = 0
		Game.loadout.changed.emit()
	await _wait(1.5)
	await _meet("ready to fight")
	_good(_lying().is_empty(), "nothing lies about")
	if host:
		await _fell(mid + Vector3(-3, 0, -3), _player, &"rivet")
		_good(Arsenal.spent(Coop.people.theirs), "the guest has nothing left")
		await _fell(mid + Vector3(3, 0, -3), _pal(), &"melee")
	else:
		await _wait(1.0)
	await _meet("fought")
	await _same("after the fight", 2)
	var spots := _lying().map(func(l: Array) -> Vector3: return l[2])
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	if host and spots.size() == 2:
		_put(spots[0])
	await _same("the host has taken one", 1)
	if not host and spots.size() == 2:
		_put(spots[1])
	await _same("the guest has taken the other", 0)
	if not host:
		var got := int(Game.loadout.reserve.get(&"rivets", 0)) + int(Game.loadout.loaded.get(&"rivet_gun", 0))
		_good(got == 6, "and has the six rivets: %d" % got)
	_put(mid + Vector3(-1.0 if host else 1.0, 0, 4.0))
	await _meet("out of the way")
	# What somebody gives, and what is let down on a rope: the rest of what is dropped goes the same way
	if host:
		Pickup.drop(_level.get_node(^"Play"), mid + Vector3(-3, 0.8, -4), &"injector", 1)
		Pickup.drop(_level, mid + Vector3(0, 0.8, -5), &"amber", 3)
		var bags := EngineBags.new()
		_level.add_child(bags)
		bags.player = _player
		bags._drop_at(mid + Vector3(3, 1.4, -4), &"shells", 6)
	await _wait(1.5)
	await _same("gifts", 3)
	await _meet("one goes")
	if host:
		await _until(func() -> bool: return Coop.link.other == 0, 20.0)
		Pickup.drop(_level, mid + Vector3(2, 0.8, -6), &"flare", 1)
		if not _good(await _until(_both, 60.0), "the guest is back"):
			return
	else:
		Coop.leave()
		await get_tree().create_timer(1.5).timeout
		if not _good(await _join(port), "the guest joins again") or not _good(await _until(func() -> bool: return _both() and Game.level != _level, 60.0), "and is in the level"):
			return
	retries += 1
	dead = false
	_take_over()
	_hands(false)
	await _wait(1.0)
	await _same("for one who has just come", 4)
	if not host:
		_put(mid + Vector3(2, 0, -6))
	await _same("and takes one", 3)
