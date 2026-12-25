extends Node
# A fight started by a flag or a script, and saved before it was won, comes back.

var bad: Array[String] = []
var arena: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open_arena() -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)

func close_arena() -> void:
	Game.reached = []
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await ticks(2)

func make(level: Node) -> EncounterZone:
	var fight := EncounterZone.new()
	fight.name = "Fight"
	fight.trigger = EncounterZone.Trigger.ON_FLAG
	fight.start_flag = &"qa_alarm"
	fight.waves = ["skitter"]
	fight.flag_on_complete = &"qa_done"
	level.add_child(fight)
	return fight

func run() -> Array[String]:
	await open_arena()
	arena.player.invulnerable = true
	var fight := make(arena)
	Game.set_flag(&"qa_alarm")
	check(fight.running, "the flag did not start the fight")
	var saved: Variant = JSON.parse_string(JSON.stringify({v = fight.save_state()})).v
	fight.free()
	var again := make(arena)
	if saved != null:
		again.load_state(saved)
	await ticks(3)
	check(again.running or again.done, "its flag is already set, so after a reload it can never start or finish")
	await close_arena()
	return bad
