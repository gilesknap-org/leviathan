extends Node
# The order of play: a level that comes twice, levels not built yet, saves in the middle, and a side
# visit that leaves the level behind it exactly as it was.

const Example := "res://tests/example_level.tscn"
var bad: Array[String] = []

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
	var path := "user://order_%s.tscn" % id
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

## Play from the start to the end and list what was entered.
func walk(built: Array[StringName]) -> Array[StringName]:
	Game.level_paths = {}
	for entry: Dictionary in Game.LEVELS:
		Game.level_paths[entry.id] = copy_as(entry.id) if entry.id in built else ""
	Game.step = 0
	var out: Array[StringName] = []
	var at := Game._built_after(-1)
	while at >= 0 and out.size() < 20:
		out.append(Game.LEVELS[at].id)
		at = Game._built_after(at)
	return out

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_order.json"
	SaveFile.erase()
	var all: Array[StringName] = [&"l1_station", &"kettle", &"heights", &"kettle", &"l2_workings", &"l3_cisterns", &"topside", &"l4_fever", &"garden", &"l5_engine"]
	check(walk(all) == all, "the full order is wrong: %s" % [walk(all)])
	check(walk([&"l1_station", &"kettle", &"l2_workings", &"l5_engine"]) == ([&"l1_station", &"kettle", &"l2_workings", &"l5_engine"] as Array[StringName]),
		"missing levels are not passed over, or the Kettle follows itself")
	check(walk([&"l2_workings", &"l3_cisterns"]) == ([&"l2_workings", &"l3_cisterns"] as Array[StringName]), "a game without its first level does not start")

	# Through the Kettle twice, with a save and a continue in the second.
	walk([&"l1_station", &"kettle", &"heights", &"l2_workings"])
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
	Game.visit(&"kettle")
	await settle()
	check(now_in(&"kettle") != null and Game.away.get("level") == "l2_workings", "the visit did not start")
	Game.visit(&"kettle")
	check(Game.away.get("level") == "l2_workings", "a visit within a visit")
	Game.save()
	Game.away = {}
	check(Game.read_save() and Game.away.get("level") == "l2_workings", "the save forgot the way back")
	Game.come_back()
	await settle()
	level = now_in(&"l2_workings")
	check(level != null and Game.away.is_empty() and Game.step == 4, "did not come back")
	if level:
		check(level.get_node_or_null("Rivets") == null, "a taken pickup came back after the visit")
		check((level.get_node("Checkpoint") as Checkpoint).used, "the checkpoint was forgotten")
		check(level.player.global_position.distance_to(Vector3(0, 0, 6)) < 1.6, "did not return to the checkpoint")
		check(Game.flag(&"example_power") == true and Game.objective == "Something half done", "flags or the objective were lost")
		check(plain(Game.loadout.to_dict()) == plain(carried) and Game.seconds >= clock, "what the player carried changed: %s to %s" % [plain(carried), plain(Game.loadout.to_dict())])

	for entry: Dictionary in Game.LEVELS:
		DirAccess.remove_absolute("user://order_%s.tscn" % entry.id)
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.away = {}
	Game.step = 0
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	return bad
