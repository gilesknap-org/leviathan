extends Node
# The order of play: a level that comes twice, levels not built yet, saves in the middle, and a side
# visit that leaves the level behind it exactly as it was.

const Example := "res://tests/example_level.tscn"
var bad: Array[String] = []
## What the copies are called, so that suites side by side keep to their own.
var copies := "order"

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func settle() -> void:
	for i in 400:
		await get_tree().process_frame
		if not Game._busy:
			break
	await get_tree().create_timer(0.3, true, false, true).timeout

## A copy of the example level that answers to another id, so that each keeps its own state.
func copy_as(id: StringName) -> String:
	var path := "user://%s_%s.tscn" % [copies, id]
	var level: Node = (load(Example) as PackedScene).instantiate()
	level.set("level_id", id)
	var packed := PackedScene.new()
	packed.pack(level)
	level.free()
	ResourceSaver.save(packed, path)
	return path

## The level being played, if it is the one expected.
func now_in(id: StringName) -> Level:
	var level := Game.level as Level
	return level if level and level.level_id == id and Game.level_id == id else null

## As it looks after a save: JSON has no whole numbers.
func plain(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

## With these of the planned levels built, the order of play from start to end.
func walk(built: Array[StringName]) -> Array[StringName]:
	Game.level_paths = {}
	for entry: Dictionary in Game.LEVELS:
		Game.level_paths[entry.id] = copy_as(entry.id) if entry.id in built or not entry.get("planned", false) else ""
	Game.step = 0
	var out: Array[StringName] = []
	var at := 0
	while at >= 0 and out.size() < 20:
		out.append(Game.LEVELS[at].id)
		at = Game._after(at)
	return out

## A save knows its chapter by name and turn, so it finds its place again when the list is another one. In the Kettle, second time.
func names_places() -> void:
	var save := Game.snapshot()
	check(save.chapter == "kettle" and save.turn == 1, "the save names %s, turn %d" % [save.chapter, save.turn])
	check(Game.turn_of(1) == 0 and Game.place_of("kettle", 1) == 3 and Game.place_of("kettle", 2) == -1, "places and turns do not match")
	save.step = 9
	Game.restore(SaveFile.upgrade(save))
	check(Game.step == 3, "the place counted for more than the name: %d" % Game.step)
	save.erase("chapter")
	save.erase("turn")
	save.step = 3
	Game.step = 0
	Game.restore(SaveFile.upgrade(save))
	check(Game.step == 3, "a save from before has lost its place: %d" % Game.step)
	# Two players have a list of their own.
	Coop.trying = [&"l1_station", &"l2_workings"]
	Coop.active = true
	Game.step = Game.place_of("l2_workings", 0)
	var pair := SaveFile.upgrade(Game.snapshot())
	Coop.trying = [&"l1_station", &"kettle", &"l2_workings"]
	Game.restore(pair)
	check(Game.chapters()[Game.step].id == &"l2_workings", "a chapter more, and the pair is in %s" % Game.chapters()[Game.step].id)
	Coop.active = false
	Coop.trying = []
	Game.restore(SaveFile.upgrade(save))

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_order.json"
	SaveFile.erase()
	var all: Array[StringName] = [&"l1_station", &"kettle", &"heights", &"kettle", &"l2_workings", &"l3_cisterns", &"topside", &"l4_fever", &"garden", &"l5_engine"]
	check(walk(all) == all, "the full order is wrong: %s" % [walk(all)])
	var main: Array[StringName] = [&"l1_station", &"l2_workings", &"l3_cisterns", &"l4_fever", &"l5_engine"]
	check(walk([]) == main, "levels not built yet are not passed over")
	var once := main.duplicate()
	once.insert(1, &"kettle")
	check(walk([&"kettle"]) == once, "the Kettle follows itself while the Heights are not built")

	# Through the Kettle twice, with a save and a continue in the second.
	walk([&"kettle", &"heights"])
	Game.new_game(Tuning.STANDARD)
	await settle()
	check(now_in(&"l1_station") != null, "a new game does not start at the first level")
	for want: Array in [[&"kettle", 1], [&"heights", 2], [&"kettle", 3]]:
		Game.next_level()
		await settle()
		check(now_in(want[0]) != null and Game.step == want[1], "expected %s at step %d, in %s at %d" % [want[0], want[1], Game.level_id, Game.step])
	Game.save()
	Game.step = 0
	check(Game.read_save() and Game.step == 3 and Game.level_index(&"kettle") == 3, "the save forgot which visit this is")
	names_places()
	Game.next_level()
	await settle()
	var level := now_in(&"l2_workings")
	check(Game.step == 4 and level != null, "the second visit does not lead on")
	if not level:
		return bad

	# Do things, reach a checkpoint, go up the hoist and come back.
	level.player.invulnerable = true
	Game.loadout.give_weapon(&"rivet_gun")
	Game.loadout.current = &"rivet_gun"
	(level.get_node("PowerSwitch") as Switch).use(level.player)
	level.player.global_position = Vector3(2, 0.1, 14)
	await get_tree().create_timer(0.3).timeout
	check(level.get_node_or_null("Rivets") == null, "the example's rivets were not taken")
	(level.get_node("Checkpoint") as Checkpoint).activate()
	Game.set_objective("Something half done")
	var carried := Game.loadout.to_dict()
	var clock := Game.seconds
	Game.go_through(&"kettle", "Checkpoint", "Checkpoint")
	await settle()
	check(now_in(&"kettle") != null and Game.looking.get("level") == "l2_workings", "the visit did not start")
	Game.save()
	check(SaveFile.read().level == "l2_workings" and SaveFile.read().checkpoint == "Checkpoint", "the save has left the story")
	var before := Game.snapshot()
	before.merge({level = "kettle", checkpoint = "", away = {level = "l2_workings", checkpoint = "Checkpoint"}}, true)
	before = SaveFile.upgrade(before)
	check(before.level == "l2_workings" and before.checkpoint == "Checkpoint", "a save made up the old hoist does not lead down again")
	Game.go_through(&"l2_workings", "Checkpoint", "Checkpoint")
	await settle()
	level = now_in(&"l2_workings")
	check(level != null and Game.looking.is_empty() and Game.step == 4, "did not come back")
	if level:
		check(level.get_node_or_null("Rivets") == null, "a taken pickup came back after the visit")
		check((level.get_node("Checkpoint") as Checkpoint).used, "the checkpoint was forgotten")
		check(level.player.global_position.distance_to(Vector3(0, 0, 6)) < 1.6, "did not return to the checkpoint")
		check(Game.flag(&"example_power") == true and Game.objective == "Something half done", "flags or the objective were lost")
		check(plain(Game.loadout.to_dict()) == plain(carried) and Game.seconds >= clock, "what the player carried changed: %s to %s" % [plain(carried), plain(Game.loadout.to_dict())])

	for entry: Dictionary in Game.LEVELS:
		DirAccess.remove_absolute("user://%s_%s.tscn" % [copies, entry.id])
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.looking = {}
	Game.step = 0
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	return bad
