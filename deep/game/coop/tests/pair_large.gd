extends "res://coop/tests/pair_bodies.gd"
# What a guest is shown of the Foreman's saw, and what their shots do: the saw runs and stops for both, also for one who joins when it is
# running, and the same shot at every part of every kind of enemy does the same whoever fires it.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_large.gd rooms=all delay=40 loss=2

const SHOT := 5.0
## "bare": with its plates torn off, and what they covered to be hit.
const SHOT_AT: Array[String] = ["foreman", "foreman bare", "brood", "warden", "stalker", "spitter", "host", "skitter"]

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	Game.level_paths = {&"l1_station": LEVEL, &"kettle": LEVEL}
	var him: Enemy
	if host:
		_good(Coop.open_game(int(args[1])) == "", "the host opens a game")
		Game.new_game(Tuning.STANDARD)
		await _until(func() -> bool: return Game.level is Level and not Game.is_busy() and Game.level.player.controlled, 60.0)
		Game.loadout.give_weapon(&"rivet_gun")
		_ready_to_look()
		him = await _come("foreman")
		him.alert(Game.level.player.global_position)
		_good(await _until(func() -> bool: return _saw(him) > 0.0, 10.0), "the saw runs before anybody joins")
		him.set_physics_process(false)
		_note("come")
	else:
		await _until(func() -> bool: return _noted("come"), 90.0)
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			if await _until(func() -> bool: return Coop.active, 3.0):
				break
	if not _good(await _until(_both, 90.0), "both are in the level"):
		return
	_ready_to_look()
	await _saws(him)
	for what in SHOT_AT:
		await _shots(what)

## Nobody falls here, and without a picture plates are only hidden.
func _awake(_e: Enemy) -> void:
	pass

func _saw(of: Enemy) -> float:
	return of.model._spin.rate

func _saws(him: Enemy) -> void:
	var id: int = await _swap_id("sawing", him)
	if not host:
		_good(await _until(func() -> bool: return Coop.foes.foe(id) != null, 10.0), "the Foreman is there")
		him = Coop.foes.foe(id)
	await _same_saw(him, "to whoever joins late", true)
	if host:
		him.set_physics_process(true)
		(him as Foreman)._vent()
		him.set_physics_process(false)
	await _same_saw(him, "as he opens", false)
	if host:
		him.set_physics_process(true)
		await _until(func() -> bool: return _saw(him) > 0.0, 15.0)
		him.set_physics_process(false)
	await _same_saw(him, "as he goes on", true)
	if host:
		him.queue_free()
	await _until(func() -> bool: return Coop.foes.foe(id) == null, 5.0)

func _same_saw(him: Enemy, when: String, runs: bool) -> void:
	await _meet("saw " + when)
	# It winds up and down.
	await _until(func() -> bool: return (him.model._spin._now > 1.0) == runs and is_equal_approx(him.model._spin._now, _saw(him)), 3.0)
	var theirs: Variant = await _swap("saw %s, turns" % when, him.model._spin._now)
	_good((him.model._spin._now > 1.0) == runs and theirs is float and absf(theirs - him.model._spin._now) < 0.01, "the saw %s %s: %.6f turns a second here, %.6f there" % ["runs" if runs else "stops", when, him.model._spin._now, theirs])

func _swap_id(what: String, e: Enemy) -> int:
	var id := Coop.foes.id_of(e) if host else 0
	return maxi(id, int(await _swap(what, id)))

func _shots(what: String) -> void:
	var e: Enemy = await _come(what.get_slice(" ", 0)) if host else null
	var id: int = await _swap_id(what, e)
	if not _good(await _until(func() -> bool: return Coop.foes.foe(id) != null, 10.0), "%s: it is there" % what):
		return
	e = Coop.foes.foe(id)
	if host:
		# It stands still, open or shut as it is put.
		e.set_physics_process(false)
		if what.ends_with("bare"):
			for plate: StringName in (e as Boss).plates:
				e.lost[plate] = true
				e.model.detach(plate, Vector3.UP)
	await _wait(0.4)
	await _meet(what + " ready")
	var spots := {}
	for box in e.model.hitboxes:
		if box.collision_layer:
			spots[[String(box.part), box.multiplier]] = box
	var theirs: Variant = await _swap(what + " spots", spots.keys())
	_good(theirs == spots.keys(), "%s: the same can be hit for both: %s" % [what, spots.keys().map(func(k: Array) -> String: return k[0])])
	var wrong: Array[String] = []
	var tried := 0
	for open: bool in ([false, true] if e is Charger else [false]):
		for way: float in [1.0, -1.0]:
			for spot: Array in spots:
				var did := []
				for by_host: bool in [true, false]:
					tried += 1
					var called := "%s shot %d" % [what, tried]
					if host:
						_restore(e, open)
						if by_host:
							_fire(e, spots[spot], way)
						else:
							_note(called)
							await _until(func() -> bool: return e.health < e.max_health, 3.0)
						did.append(snappedf(e.max_health - e.health, 0.01))
					elif not by_host:
						await _until(func() -> bool: return _noted(called), 20.0)
						_fire(e, spots[spot], way)
				if host and (did[0] <= 0.0 or absf(did[0] - did[1]) > 0.02):
					wrong.append("%s %s from %s: %s and %s" % [spot[0], "open" if open else "shut", "the front" if way > 0.0 else "behind", did[0], did[1]])
	if host:
		_good(wrong.is_empty(), "%s: a shot does the same whoever fires it, %d tried %s" % [what, tried / 2, "; ".join(wrong)])
	await _meet(what + " over")
	if host:
		e.queue_free()
	await _until(func() -> bool: return Coop.foes.foe(id) == null, 5.0)

func _restore(e: Enemy, open: bool) -> void:
	e.health = e.max_health
	e._poise = 0.0
	e._part_damage.clear()
	if e is Charger:
		e.dazed = 5.0 if open else 0.0
	if e is Boss:
		e.open = 5.0 if open else 0.0

func _fire(e: Enemy, box: Hitbox, way: float) -> void:
	box.take_hit(Hit.make(SHOT, &"rivet", Game.level.player, box.global_position, e.forward() * -way))
