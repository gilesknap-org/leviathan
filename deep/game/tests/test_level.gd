extends Node
# The example level: zones, doors, switch, encounter, checkpoint, save and restore.

const Example := "res://tests/example_level.tscn"
var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout

func run() -> Array[String]:
	SaveFile.path = "user://test_level.json"
	SaveFile.erase()
	Engine.time_scale = 1.0
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 10}})
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.objective = ""
	var level: Level = load(Example).instantiate()
	add_child(level)
	await wait(0.4)
	var player := level.player
	player.invulnerable = true
	check(level.zone != null and level.zone.title == "The Landing", "zone not entered at start")
	check(Game.objective == "Find the power switch", "first objective missing")
	check(Story.pending() == &"d1_hub", "zone did not ask for its line")
	var before: int = Game.loadout.reserve[&"rivets"] if Game.loadout.reserve.has(&"rivets") else Game.loadout.reserve.rivets
	player.global_position = Vector3(2, 0.1, 14)
	await wait(0.2)
	check(Game.loadout.reserve.get(&"rivets", 0) > before, "pickup not taken by walking over it")
	var door: Door = level.get_node("Door")
	door.toggle()
	check(not door.is_open, "door opened without power")
	(level.get_node("PowerSwitch") as Switch).use(player)
	check(Game.flag(&"example_power") == true, "switch did not set its flag")
	door.toggle()
	check(door.is_open, "door did not open with power")
	player.global_position = Vector3(0, 0.1, 6)
	await wait(0.2)
	check(SaveFile.read().checkpoint == "Checkpoint", "checkpoint did not save")
	var fight: EncounterZone = level.get_node("Fight")
	player.global_position = Vector3(0, 0.1, -4)
	await wait(0.3)
	check(fight.running and door.locked() and not door.is_open, "encounter did not start and lock in")
	var map := (level.get_node("Navigation") as NavigationRegion3D).get_navigation_map()
	check(NavigationServer3D.map_get_iteration_id(map) > 0, "navigation was not baked")
	var spawned := 1
	for i in 80:
		await wait(0.25)
		for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
			if e.alive and e.targetable() or e.dormant:
				spawned += 1
				var hit := Hit.make(500, &"blast", player, e.global_position, Vector3.UP)
				e.take_hit(hit)
		if fight.done:
			break
	check(fight.done, "encounter never completed (%d left)" % fight.remaining())
	check(spawned >= 5, "expected at least 5 enemies, saw %d" % spawned)
	check(not door.locked(), "door still sealed after the fight")
	check(Game.flag(&"example_done") == true, "completion flag missing")
	level.get_node("Nook")._entered(player)
	check(level.secrets() == Vector2i(1, 1), "secret not counted")
	level_round_trip(level)
	level.queue_free()
	await wait(0.1)
	# Come back as a restart from the checkpoint would.
	var again: Level = load(Example).instantiate()
	add_child(again)
	await wait(0.3)
	check((again.get_node("Fight") as EncounterZone).done, "finished encounter came back")
	check(again.get_node_or_null("Rivets") == null, "taken pickup came back")
	check(again.player.global_position.distance_to(Vector3(0, 0, 6)) < 1.6, "did not start at the checkpoint")
	check(again.secrets() == Vector2i(1, 1), "secret forgotten")
	again.queue_free()
	await wait(0.1)
	SaveFile.erase()
	Game.checkpoint_id = ""
	return bad

func level_round_trip(level: Level) -> void:
	Game.level = level
	Game.level_id = &"example"
	Game.save()
	var data := SaveFile.read()
	check(data.level == "example", "level id not saved")
	Game.restore(data)
	check(Game.level_states.has("example"), "level state not saved")
