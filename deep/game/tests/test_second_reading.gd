extends Node
# What was found by reading the game for two once more: one press holds one handle, and one person has one hand on a gate; the
# partner is known to come back to a place; the hopper chain counts as the cage comes in; what was known when a chapter began is known
# when it begins again; a clue of several parts is read out whole. Two real machines: levels/l2_workings/test/pair_again.gd and coop/tests/pair_begins.gd.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array[String]:
	await _one_press()
	await _their_zones()
	_pulled_early()
	_ore_as_seen()
	_known_again()
	await _all_he_said()
	return bad

# ---- a gate for two ----------------------------------------------------

class Stage extends CoopStage:
	var real := Player.new()
	func _spawn_player() -> void:
		real.name = "Player"
		real.set_meta(&"coop_slot", 0)
		real.position = Vector3(0, 0, 1.5)
		add_child(real)
		player = real
		b = _one("Moss", 1)

func _key(on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.keycode = KEY_E
	e.pressed = on
	Input.parse_input_event(e)

func _face(p: Player, at: Vector3) -> void:
	var to := at - p.view.aim_origin()
	p.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func _one_press() -> void:
	var s := Stage.new()
	s.starts = [Vector3.ZERO, Vector3(0, 0, 8)]
	s.slab(Vector3(-20, -1, -20), Vector3(20, 0, 20))
	var gate := TwoHander.new()
	gate.width = 1.6
	s.add_child(gate)
	get_tree().root.add_child(s)
	get_tree().current_scene = s
	await s.ticks(20)
	var me := s.real
	var left := gate.handles[0]
	var right := gate.handles[1]
	_face(me, left.use_point())
	await s.ticks(10)
	_key(true)
	check(await s.until(func() -> bool: return left.holder == me, 1.0), "a handle is not held")
	_face(me, right.use_point())
	await s.ticks(90)
	check(me.interact.target == right, "the other handle is not in view")
	check(left.holder == me and right.holder == null and not gate.is_open, "one press holds two handles, and one alone has the gate of two open")
	_key(false)
	await s.ticks(5)
	_key(true)
	check(await s.until(func() -> bool: return right.holder == me, 1.0) and left.holder == null, "a new press does not hold the other handle")
	_key(false)
	await s.ticks(5)
	# Whatever their machine says
	for id: String in ["Handle0", "Handle1"]:
		gate._hear(&"grip", 1, [id, true, Vector2.ZERO])
	await s.ticks(90)
	check(not gate.is_open and gate.hands("Handle0") == 0 and gate.hands("Handle1") == 1, "one pulls at both handles")
	gate._hear(&"grip", 0, ["Handle0", true, Vector2.ZERO])
	check(await s.until(func() -> bool: return gate.is_open, 3.0), "two do not get it open")
	s.queue_free()
	await get_tree().process_frame

# ---- where the partner is ----------------------------------------------

func _their_zones() -> void:
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	for i in 3:
		await get_tree().physics_frame
	var player := arena.player
	player.invulnerable = true
	player.global_position = Vector3(12, 0.1, -12)
	for i in 5:
		await get_tree().physics_frame
	var told := []
	arena.zone_entered.connect(func(z: Zone, first: bool) -> void: told.append([String(z.name), first]))
	for i in 2:
		var z := Zone.new()
		z.name = "Z%d" % i
		z.position = Vector3(-6 + i * 5.5, 1, 14)
		z.size = Vector3(6, 4, 6)
		z.objective = "Place %d" % i
		arena.add_child(z)
	var them := CoopPartner.new()
	them.position = Vector3(-6, 0.1, 13)
	arena.add_child(them)
	var go := func(x: float) -> void:
		them.global_position.x = x
		for i in 5:
			await get_tree().physics_frame
	await go.call(-6.0)
	check(told == [["Z0", true]], "the partner's first place: %s" % [told])
	await go.call(-3.2)
	await go.call(0.5)
	check(told.slice(1) == [["Z1", true]], "their second: %s" % [told])
	Game.set_objective("Something else")
	await go.call(-3.2)
	await go.call(-6.0)
	check(told.slice(2) == [["Z0", false]], "nobody hears that the partner is back: %s" % [told])
	check(Game.objective == "Something else", "a place says once what to do")
	# Half over the edge and back
	await go.call(-3.2)
	await go.call(-6.0)
	check(told.slice(3) == [["Z1", false], ["Z0", false]], "over the edge and back: %s" % [told])
	arena.queue_free()
	await get_tree().process_frame

# ---- the ore hoist -----------------------------------------------------

class Hoist extends CounterLift:
	var load := 2.0
	func weights() -> Vector2:
		return Vector2(load, ore)

func _pulled_early() -> void:
	var lift := Hoist.new()
	add_child(lift)
	lift.set_physics_process(false)
	var until := func(there: Callable) -> bool:
		for i in 1200:
			if there.call():
				return true
			lift.run(1.0 / 60.0)
		return false
	var from := func(p: float, load: float) -> void:
		lift.p = p
		lift.speed = 0.0
		lift.load = load
		lift.ore = CounterLift.LOW
	from.call(1.0, 2.0)
	check(until.call(func() -> bool: return lift.p < 0.12), "the cage does not come down")
	lift.act(&"fill", 1, null)
	check(lift.ore < 1.0, "the skip is filled on its way")
	check(until.call(func() -> bool: return lift.p == 0.0) and lift.ore > 1.4, "the chain is pulled as the cage comes in, and nothing comes of it")
	from.call(0.0, 0.0)
	check(until.call(func() -> bool: return lift.p > 0.88), "the cage does not go up")
	lift.act(&"fill", 1, null)
	check(until.call(func() -> bool: return lift.p == 1.0) and lift.ore > 1.4, "nor when it comes in at the top")
	from.call(1.0, 2.0)
	until.call(func() -> bool: return lift.p < 0.5)
	lift.act(&"fill", 1, null)
	check(until.call(func() -> bool: return lift.p == 0.0) and lift.ore < 1.0, "a pull half-way counts")
	# Whoever weighed it down lets go at the last moment
	from.call(1.0, 2.0)
	until.call(func() -> bool: return lift.p < 0.19)
	lift.act(&"fill", 1, null)
	lift.load = 0.0
	check(until.call(func() -> bool: return lift.p == 1.0) and lift.ore < 1.0, "a pull counts at the other end")
	lift.free()

## The ore stands on the skip's floor and inside its sides, however much there is. It pours in, runs out with the weight, and is
## there at once after a load.
func _ore_as_seen() -> void:
	var lift := Hoist.new()
	lift.ore_edge = 0.56
	lift.ore_falls = 0.7
	add_child(lift)
	lift.set_physics_process(false)
	var ore := lift._heap.get_child(0) as MeshInstance3D
	for much: float in [CounterLift.LOW, 1.0, CounterLift.FULL]:
		lift.take([1.0, much], true)
		var box := lift.skip.global_transform.affine_inverse() * ore.global_transform * ore.get_aabb()
		check(lift.ore_seen == much and not lift.pouring(), "%.2f of ore is not there at once after a load" % much)
		check(box.position.y >= 0.0 and box.end.y < 1.2 and box.end.x < lift.deck.x * 0.5 and box.end.z < lift.deck.z * 0.5, "%.2f of ore reaches out of the skip: %s" % [much, box])
	lift.take([1.0, CounterLift.LOW], true)
	lift.act(&"fill", 0, null)
	lift.follow(0.5)
	check(lift.ore == CounterLift.FULL and lift.ore_seen == CounterLift.LOW and lift.pouring(), "the ore is in the skip before it has fallen")
	for i in 120:
		lift.follow(1.0 / 60.0)
	check(lift.ore_seen == CounterLift.FULL and not lift.pouring(), "the ore never comes up to what it weighs")
	lift.free()

# ---- a chapter begun again ---------------------------------------------

func _known_again() -> void:
	var was := [Game.journal, Game.measured, Game.clues, Game.flags]
	Game.flags = {}
	# Found in the first chapter and the second, and then the first was begun again: the second is still to come
	Game.journal = [{id = "early", title = "", text = ""}, {id = "late", title = "", text = "", later = true}, {id = "last", title = "", text = "", later = true}]
	Game.measured = {"early": {times = 1}, "late": {times = 1, later = true}, "last": {times = 1, later = true}}
	Game.clues = [{id = "d1_span"}, {id = "d2_hub", later = true}, {id = "d2_spitter", later = true}]
	Game._set_back({read = ["early", "late"], measured = ["early", "late"], clues = ["d1_span", "d2_hub"]})
	var read := Game.read_so_far().map(func(entry: Dictionary) -> String: return entry.id)
	check(read == ["early", "late"], "the third chapter begins again, and of the pages known then these are to be read: %s" % [read])
	check(Game.measured_so_far() == ["early", "late"], "of the heights: %s" % [Game.measured_so_far()])
	check(Clues.so_far() == ["d1_span", "d2_hub"], "of the clues: %s" % [Clues.so_far()])
	Game._set_back({read = ["early"], measured = ["early"], clues = ["d1_span"]})
	check(Game.read_so_far().size() == 1 and Game.measured_so_far().size() == 1 and Clues.so_far().size() == 1, "what came later is seen in an earlier chapter")
	Game.journal = was[0]
	Game.measured = was[1]
	Game.clues = was[2]
	Game.flags = was[3]

# ---- a clue of several parts -------------------------------------------

func _all_he_said() -> void:
	var was := [Game.clues, Game.flags]
	Game.flags = {}
	Game.clues = [{id = "d2_spitter"}, {id = "d1_span"}, {id = "d2_store_two"}]
	var given := Clues.by_place()
	check(given.size() == 2 and given[0].title == "Timber Store", "not the clues that were given: %s" % [given])
	var book := JournalScreen.new()
	add_child(book)
	for i in 3:
		await get_tree().process_frame
	var on := func() -> String: return book._voice.stream.resource_path.get_file().get_basename() if book._voice.playing else ""
	book._show(given[0])
	book._listen(given[0])
	check(on.call() == "d2_store_two", "the newest is read out first: '%s'" % on.call())
	book._voice.stop()
	book._voice.finished.emit()
	check(on.call() == "d2_spitter", "then the one below it: '%s'" % on.call())
	check(book.footer.contains("Stop"), "and it can be stopped")
	book._voice.stop()
	book._voice.finished.emit()
	check(on.call() == "" and book.footer.contains("Listen"), "after the last it is over: '%s'" % on.call())
	book._listen(given[0])
	book._listen(given[0])
	check(not book._voice.playing, "it does not stop")
	book._voice.finished.emit()
	check(not book._voice.playing, "it goes on after it was stopped")
	book._listen(given[0])
	book._show(given[1])
	check(not book._voice.playing, "one is read out while another is looked at")
	book.queue_free()
	Game.clues = was[0]
	Game.flags = was[1]
	await get_tree().process_frame
