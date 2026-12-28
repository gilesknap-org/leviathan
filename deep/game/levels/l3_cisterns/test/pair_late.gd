extends "res://levels/l3_cisterns/test/pair_tide.gd"
# What goes wrong between two in the Cisterns when one of them comes late, stands elsewhere, or reaches for the same thing.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l3_cisterns/test/pair_late.gd delay=40 loss=2 most=300 rooms=strip   or grab, rest, pump, her, stand, awake, joined by +

# A word lost while the level loads is sent again only much later, and all that follows waits for it: at worst as long as the network
# keeps a line at all (CoopLink.PATIENCE). What is wrong after that is wrong for good.
const LATE := CoopLink.PATIENCE.x / 1000.0

var _port := 0

func play(args: PackedStringArray) -> void:
	_port = int(args[1])
	await super(args)

# ---- one strip for two hands -------------------------------------------

func _strip() -> void:
	var room := _find("Puzzle_cards") as PuzzleRoom
	await _come_to(room)
	_good(await _until(func() -> bool: return room.built() and room.get_child(0) is CardsPuzzle, 20.0), "the room is there")
	var p := room.get_child(0) as CardsPuzzle
	_put(p.to_global(Vector3(1.2 if host else 0.0, 0.1, -1.6)))
	_good(await _ticks_until(func() -> bool: return p._inside.size() == 2, 6.0), "both are in it")
	await _meet("strips")
	var pegs := p.pegs
	var one := p.strip(CardsPuzzle.CARDS[0])
	var two := p.strip(CardsPuzzle.CARDS[1])
	# One takes it: for the other it is gone
	if host:
		pegs.pick(one, _player)
	if not host:
		_good(await _ticks_until(func() -> bool: return not one.is_visible_in_tree(), LATE), "what the other has is not there to be taken")
	await _meet("one has it")
	if host:
		pegs.put(one.value)
	_good(await _ticks_until(func() -> bool: return one.is_visible_in_tree() and pegs.held == null, LATE), "hung back it is there again")
	# Both in the same moment
	var theirs: float = await _swap("ready", Coop.clock())
	var when := maxf(theirs, Coop.clock()) + 0.6
	await _ticks_until(func() -> bool: return Coop.clock() >= when, 4.0)
	pegs.pick(two, _player)
	await _secs(0.8)
	var has := pegs.held == two
	var other: bool = await _swap("has", has)
	for turn in int(LATE):
		if has != other:
			break
		await _secs(1.0)
		has = pegs.held == two
		other = await _swap("has%d" % turn, has)
	_good(has != other, "one of the two has it: %s here, %s there" % [has, other])
	if has:
		pegs.put(6)
	await _ticks_until(func() -> bool: return two.value == 6 and two.is_visible_in_tree(), LATE)
	var there: int = await _swap("hangs", two.value)
	_good(two.value == 6 and there == 6 and two.is_visible_in_tree(), "and where it is hung it hangs for both: %d and %d" % [two.value, there])
	# The guest's own hand is not forgotten
	if not host:
		pegs.pick(one, _player)
		await _secs(0.3)
		pegs.put(5)
	await _secs(1.0)
	await _ticks_until(func() -> bool: return one.value == 5, LATE)
	there = await _swap("last", one.value)
	# Until the host has heard of it, its older word may hang the strip back here for a while
	_good(await _ticks_until(func() -> bool: return one.value == 5, LATE) and there == 5, "what the guest hangs stays: %d and %d" % [one.value, there])
	# Whoever goes out of the room with one in the hand has hung it back
	if not host:
		pegs.pick(two, _player)
	if host:
		_good(await _ticks_until(func() -> bool: return not two.is_visible_in_tree(), LATE), "gone here too while the guest has it")
	await _meet("gone")
	if not host:
		_put(p.to_global(Vector3(0.5, 0.1, 6.0)))
	await _secs(1.0)
	_good(await _ticks_until(func() -> bool: return two.is_visible_in_tree() and two.value == 6, LATE), "left behind it hangs where it was")

## Both reach for the same strip in the same moment, ten times. The host hangs it back before the news of the guest's hand is there,
## and the guest, who still holds it, has to give it back: once all is quiet no strip is missing on either side.
func _grab() -> void:
	var room := _find("Puzzle_cards") as PuzzleRoom
	await _come_to(room)
	_good(await _until(func() -> bool: return room.built() and room.get_child(0) is CardsPuzzle, 20.0), "the room is there")
	var p := room.get_child(0) as CardsPuzzle
	_put(p.to_global(Vector3(1.2 if host else 0.0, 0.1, -1.6)))
	_good(await _ticks_until(func() -> bool: return p._inside.size() == 2, 6.0), "both are in it")
	var gone := 0
	for turn in 10:
		var it := p.strip(CardsPuzzle.CARDS[turn % CardsPuzzle.CARDS.size()])
		var theirs: float = await _swap("grab%d" % turn, Coop.clock())
		var when := maxf(theirs, Coop.clock()) + 0.6
		await _ticks_until(func() -> bool: return Coop.clock() >= when, 4.0)
		p.pegs.pick(it, _player)
		await _secs(0.03 * (turn % 3) if host else 1.0)
		if p.pegs.held:
			p.pegs.put(it.value)
		await _meet("grabbed%d" % turn)
		if not await _ticks_until(func() -> bool: return p.pegs.theirs == null and it.is_visible_in_tree(), LATE):
			gone += 1
			p.pegs.they_drop()
	_good(gone == 0, "after ten grabs at once nothing is missing: %d were" % gone)

# ---- a hunter in a place to think ---------------------------------------

func _spared() -> Array:
	return super() + [&"Nave"]

func _rest() -> void:
	var room := _find("Puzzle_cards") as PuzzleRoom
	await _come_to(room)
	_good(await _until(func() -> bool: return room.built() and room.get_child(0) is CardsPuzzle, 20.0), "the room is there")
	var p := room.get_child(0) as CardsPuzzle
	_put(p.to_global(Vector3(1.6 if host else -1.6, 0.1, -4.0)))
	_good(await _ticks_until(func() -> bool: return p._inside.size() == 2, 6.0), "both are in it")
	var arms := _player.arsenal
	_good(arms.current != &"", "with a weapon: %s" % arms.current)
	await _secs(1.5)
	_good(not arms._ready_to_fire(), "which stays down while nothing happens")
	await _meet("at rest")
	var foe := _level.get_node(^"Play/Nave/Stalker0") as Enemy
	if host:
		_keep_at_it(foe, p.to_global(Vector3(0, 0.1, -1.0)))
	var came := [false]
	var up := await _ticks_until(func() -> bool:
		came[0] = came[0] or p._inside.any(func(who: Player) -> bool: return who.global_position.distance_to(foe.global_position) < 4.0)
		return arms._ready_to_fire(), 25.0)
	_good(up, "something hunts them in here (inside: %s), and the weapon is up" % came[0])
	await _meet("up")
	if host:
		foe.take_hit(Hit.make(99999.0, &"bullet", _player, foe.global_position, Vector3.UP))
	_good(await _ticks_until(func() -> bool: return not foe.alive, 6.0), "it is dead")
	await _secs(6.0)
	_good(not arms._ready_to_fire(), "and the weapon rests again")

## In sight of both. By itself it hears nothing more and goes, or stands behind the wall, before the news of it has come to the other side.
func _keep_at_it(foe: Enemy, spot: Vector3) -> void:
	while is_instance_valid(foe) and foe.alive:
		if foe.global_position.distance_to(spot) > 1.5:
			foe.global_position = spot
			foe.reset_physics_interpolation()
		foe.alert(_player.global_position)
		await _secs(0.3)

# ---- a pump that is held -----------------------------------------------

func _pump() -> void:
	var lock := _level.find_children("*", "PairLocks", true, false)[0] as PairLocks
	var beam := lock._beams[0]
	_put(_level.get_node(^"Play").to_global(PairLocks.PUMPS[0][2]) if host else Vector3(-34, 8, 4))
	await _meet("at the pump")
	if host:
		lock._hear(&"grip", 0, ["Shore", true, Vector2.ZERO])
	_good(await _ticks_until(func() -> bool: return lock.q > 0.99, 12.0), "the water comes up")
	await _secs(1.5)
	var low := [INF, -INF]
	await _ticks_until(func() -> bool:
		low[0] = minf(low[0], beam.rotation.x)
		low[1] = maxf(low[1], beam.rotation.x)
		return false, 2.0)
	_good(low[1] - low[0] > 0.3, "it is still seen to be pumped at the top: %.2f" % (low[1] - low[0]))
	await _meet("held")
	if host:
		lock._hear(&"grip", 0, ["Shore", false, Vector2.ZERO])
	await _secs(1.5)
	_good(absf(beam.rotation.x - 0.3) < 0.05, "and let go it rests: %.2f" % beam.rotation.x)

# ---- Vance -------------------------------------------------------------

func _her() -> void:
	var at := (_find("AtHer") as Node3D).global_position
	var told: Array[String] = []
	Game.toast.connect(func(text: String, _icon: StringName) -> void: told.append(text))
	var scenes: Array[StringName] = []
	Story.cutscene_started.connect(func(id: StringName) -> void: scenes.append(id))
	if host:
		Game.set_flag(&"puzzle_cards")
	_put(Vector3(5, 23.5, 80) if not host else Vector3(5, 23.9, 78))
	await _meet("far off")
	if host:
		_put(at)
	await _secs(3.5)
	_good(not Game.flag(&"l3_at_her") and scenes.is_empty(), "with one of them far away nothing begins")
	if host:
		_good(told.any(func(t: String) -> bool: return t.begins_with("Wait for")), "and whoever is there is told: %s" % [told])
	await _meet("waited")
	# Both there, but in the middle of a fight; and when it is over one has run off
	var foe: Enemy
	if host:
		foe = (load("res://enemies/skitter.tscn") as PackedScene).instantiate()
		foe.dormant = true
		_level.add_child(foe)
		foe.global_position = Vector3(5, 24, 60)
		Game.enter_combat(foe)
	await _meet("a fight")
	if not host:
		_put(at + Vector3(0.9, 0, 0.4))
	_good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l3_at_her")), 6.0), "together they are there")
	_good(scenes.is_empty(), "but not in the middle of a fight")
	await _meet("still a fight")
	if not host:
		_put(Vector3(5, 23.5, 80))
	await _meet("one runs off")
	await _secs(0.5)
	if host:
		Game.leave_combat(foe)
		foe.queue_free()
	await _secs(3.0)
	_good(scenes.is_empty(), "the fight is over, and it waits for the one who ran")
	await _meet("nothing yet")
	if not host:
		_put(at + Vector3(0.9, 0, 0.4))
	_good(await _ticks_until(func() -> bool: return &"cs_lab" in scenes, 8.0), "back again they both see it")
	_good(await _until(func() -> bool: return bool(Game.flag(&"l3_found")) and not Story.in_cutscene, 60.0), "to the end")

# ---- coming late -------------------------------------------------------

## The guest goes, and is back as soon as may be. Returns once they are here.
func _go_and_come() -> void:
	await _meet("going")
	if not host:
		await _secs(0.5)
		Coop.leave()
		await _secs(1.5)
		_good(await _join(_port), "the guest is let in again")
	else:
		await _until(func() -> bool: return Coop.link.other == 0, 20.0)

func _back() -> void:
	_good(await _until(func() -> bool: return _both() and Game.level_id == &"l3_cisterns", 90.0), "both are there again")
	_take_over()
	_hands(false)

func _stand() -> void:
	_put(Vector3(5, 23.5, 90) if host else Vector3(3, 23.5, 90), PI)
	_good(await _ticks_until(func() -> bool: return (_find("Finale") as CisternFinale).running, 15.0), "the stand has begun")
	await _go_and_come()
	await _back()
	var stand := _find("Finale") as CisternFinale
	_good(await _ticks_until(func() -> bool: return stand.running, 4.0), "whoever comes in the middle of it is in it")
	# Right after loading the clocks of the two are not yet one, and what the host says once a second may be held up
	await _secs(6.0)
	var theirs: float = await _swap("late", stand.time - Coop.clock())
	_good(absf(stand.time - Coop.clock() - theirs) < 0.6, "and as far on: %.1f s, %.2f apart" % [stand.time, absf(stand.time - Coop.clock() - theirs)])
	_good(stand._rumble != null and stand._rumble.volume_db > -30.0, "and hears it come: %.0f dB" % (stand._rumble.volume_db if stand._rumble else -99.0))

func _awake() -> void:
	_put(Vector3(5, 23.5, 90) if host else Vector3(3, 23.5, 90), PI)
	_good(await _ticks_until(func() -> bool: return (_find("Finale") as CisternFinale).running, 15.0), "the stand has begun")
	if host:
		(_find("Finale") as CisternFinale).running = false
	await _go_and_come()
	if host:
		# She wakes while they are on their way in
		await _until(func() -> bool: return Coop.link.other != 0 and Coop.tale._wants_in >= 0 or Coop.tale.settled(), 60.0)
		Game.set_flag(&"l3_lake")
		Game.set_flag(&"revealed")
		(_find("Finale") as CisternFinale).settle()
		Coop.tell(_find("Finale"), &"awake")
	await _back()
	var stand := _find("Finale") as CisternFinale
	var from := _player.global_position.y
	_good(await _ticks_until(func() -> bool: return stand.eye.target == _player, 12.0), "she looks at whoever has just come")
	_good(await _ticks_until(func() -> bool: return stand.eye.wake > 0.9 and stand.eye.open > 0.5, 10.0), "and is awake: %.2f, open %.2f" % [stand.eye.wake, stand.eye.open])
	var high := [from]
	_good(await _ticks_until(func() -> bool:
		high[0] = maxf(high[0], _player.global_position.y)
		return _level.finished, 40.0), "then the chapter ends")
	_good(high[0] > from + 6.0, "and this one was carried off too, %.0f m up" % (high[0] - from))
