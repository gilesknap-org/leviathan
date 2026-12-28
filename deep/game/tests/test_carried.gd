extends Node
# What is carried for a purpose, over the health (ui/carried.gd): found, fitted, spent, saved and loaded, and only on the levels it matters on.
# For two: carried in levels/l2_workings/test/pair_again.gd, and tokens_host and car in coop/tests/pair.gd.

const M := Carried.MISSING
const H := Carried.HELD
const F := Carried.FITTED

var bad: Array[String] = []
var place: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open(id: String, step := -1) -> void:
	Game.level_id = StringName(id)
	Game.step = step if step >= 0 else Game.place_of(id, 0)
	Game.reached = [id]
	place = load("res://levels/%s/%s.tscn" % [id, id]).instantiate()
	place.intro_cutscene = &""
	add_child(place)
	await ticks(6)
	place.player.invulnerable = true

func close() -> void:
	Story.stop()
	place.queue_free()
	await ticks(2)

func shown() -> Carried:
	return ((place.hud as Hud).vitals as Vitals).carried

func now(want: Array, what: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	check(shown()._now == want, "%s: it shows %s, not %s" % [what, shown()._now, want])

## Some seconds later.
func later(seconds: float) -> void:
	place.player.controlled = true
	for i in 20:
		shown()._process(seconds / 20.0)

func bright(on: float, what: String) -> void:
	check(is_equal_approx(shown()._alpha, on), "%s: it is %.2f bright, not %.2f" % [what, shown()._alpha, on])

func reload(what: String) -> void:
	Game.checkpoint_id = "Play/CheckOffice" if place.level_id == &"l2_workings" else ""
	check(Game.save(), what + ": no save")
	var id := String(place.level_id)
	var step := Game.step
	await close()
	Game.flags = {}
	Game.restore(SaveFile.read())
	await open(id, step)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_carried.json"
	SaveFile.erase()
	fresh()
	await _workings()
	fresh()
	await _tokens()
	fresh()
	_single()
	_named()
	fresh()
	Game.reached = []
	Game.step = 0
	SaveFile.erase()
	SaveFile.path = old
	return bad

func fresh() -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.objective = ""
	Game.looking = {}
	Game.level_states = {}
	Game.level_starts = {}
	Game.checkpoint_id = ""
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})

func _workings() -> void:
	await open("l2_workings")
	await now([], "before the first fuse")
	later(1.0)
	bright(0.0, "before the first fuse")
	(place.get_node("Play/FuseEast") as Pickup).take(place.player)
	await now([H, M, M], "one fuse in hand")
	check(Carried.number(shown()._now) == "1 / 3" and shown()._lit[0] > 0.9 and shown()._lit[1] == 0.0, "the new fuse does not stand out: %s %s" % [Carried.number(shown()._now), shown()._lit])
	later(1.0)
	bright(1.0, "just found")
	later(Carried.NEWS)
	bright(Carried.QUIET, "a while later")
	await _drawn()
	var foe := Node.new()
	add_child(foe)
	Game.enter_combat(foe)
	later(1.0)
	bright(Carried.QUIET, "in a fight")
	Game.leave_combat(foe)
	foe.free()
	place.player.sensed.emit(Vector3.INF, 0.0)
	later(1.0)
	bright(1.0, "asked what there is to do")
	await reload("one fuse in hand")
	await now([H, M, M], "loaded with a fuse in hand")
	check(shown()._lit == [0.0, 0.0, 0.0], "loaded, it is told as news")
	later(1.0)
	bright(Carried.QUIET, "loaded")
	place.call(&"_fit")
	await now([F, M, M], "one fuse fitted")
	(place.get_node("Play/FuseSump") as Pickup).take(place.player)
	await now([F, H, M], "one fitted, one in hand")
	check(Carried.number(shown()._now) == "2 / 3", "one fitted and one in hand are %s" % Carried.number(shown()._now))
	await reload("one fitted, one in hand")
	await now([F, H, M], "loaded with one fitted, one in hand")
	(place.get_node("Play/FuseTimber") as Pickup).take(place.player)
	await now([F, H, H], "one fitted, two in hand")
	place.call(&"_fit")
	await now([F, F, F], "all fitted")
	later(1.0)
	bright(1.0, "just fitted")
	later(Carried.NEWS + 1.0)
	bright(0.0, "all done with")
	check(not shown().visible, "all done with, and it still shows")
	await reload("all fitted")
	later(1.0)
	bright(0.0, "loaded with all fitted")
	await close()

## How often it is drawn in a few pictures.
func drawn() -> int:
	var before := Carried.painted
	for i in 4:
		await get_tree().process_frame
	return Carried.painted - before

## It is drawn, on the map as well; when nothing changes it is let be, and what changes how it looks draws it again.
func _drawn() -> void:
	await drawn()
	check(await drawn() == 0, "it is drawn again though nothing has changed")
	var big := Settings.num(&"hud_size")
	Settings.put(&"hud_size", 1.7)
	check(await drawn() == 1, "another size does not draw it again")
	Settings.put(&"hud_size", big)
	await drawn()
	var window := get_window()
	var was := window.size
	window.size = was + Vector2i(0, 200)
	check(await drawn() > 0, "another window does not draw it again")
	window.size = was
	await drawn()
	Settings.device_changed.emit()
	check(await drawn() <= 1, "another device keeps drawing it")
	place.player.sensed.emit(Vector3.INF, 0.0)
	check(await drawn() > 0, "it is not drawn as it grows brighter")
	later(Carried.NEWS + 1.0)
	await drawn()
	var hud: Hud = place.hud
	hud.open_screen("res://ui/notebook.gd", {page = Notebook.MAP})
	check(await drawn() > 0, "the map does not draw it")
	hud._open.close()
	await drawn()
	bright(Carried.QUIET, "after the map")

func _tokens() -> void:
	await open("heights")
	await now([], "before the first token")
	for i in 3:
		(place.get_node("Play/" + ["TokenLake", "TokenArcade", "RailwayToken"][i]) as HeightsToken)._use(place.player)
		await now([[H, M, M], [H, H, M], [H, H, H]][i], "%d tokens" % (i + 1))
	await close()
	# On to the Kettle, where the slot takes them
	Game.level_states = {}
	await open("kettle", 3)
	await now([H, H, H], "the Kettle, with the tokens")
	later(1.0)
	bright(Carried.QUIET, "the Kettle, with the tokens")
	await reload("the Kettle, with the tokens")
	await now([H, H, H], "the Kettle, loaded")
	(place.find_child("TokenSlot", true, false) as KettleSlot)._use(place.player)
	await now([F, F, F], "paid")
	later(Carried.NEWS + 1.0)
	bright(0.0, "paid")
	await close()

## The things there is one of, and nothing at all on a level that has no use for them.
func _single() -> void:
	for kind in Carried.KINDS:
		Game.flags = {}
		for level: StringName in kind.on:
			Game.level_id = level
			check(Carried.here().is_empty(), "%s: shown on %s before it is found" % [kind.id, level])
			Game.set_flag(kind.found[0])
			check(Carried.here() == kind and Carried.states(kind).count(H) == 1, "%s: not shown on %s" % [kind.id, level])
			Game.flags = {}
		Game.set_flag(kind.found[0])
		for entry in Game.LEVELS:
			Game.level_id = entry.id
			check(entry.id in kind.on or Carried.here().is_empty(), "%s: shown on %s" % [kind.id, entry.id])
		if kind.found.size() == 1:
			check(Carried.number(Carried.states(kind)) == "", "%s: a number for the only one" % kind.id)

## A flag with another name in the level would leave it out of sight for good.
func _named() -> void:
	for pair: Array in [["l3_cisterns/l3_cisterns.tscn", 'flag_on_take = &"l3_fork"'], ["topside/topside.tscn", 'flag_on_take = &"topside_rope"'],
			["l3_cisterns/cistern_membrane.gd", 'flag := &"l3_wall_open"']]:
		check(FileAccess.get_file_as_string("res://levels/" + pair[0]).contains(pair[1]), "%s has no %s" % pair)
