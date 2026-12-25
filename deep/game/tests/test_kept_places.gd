extends Node
# What a save keeps in the quiet rooms, and that a boss still wakes after a reload.

const ROOMS := {boiler = "l1_station", post_1 = "l1_station", switchyard = "l2_workings", post_2 = "l2_workings", cards = "l3_cisterns", locks = "l3_cisterns",
	rhythm = "l4_fever", railway = "heights", lens = "topside", ring = "topside", duet = "garden"}

var bad: Array[String] = []
var place: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open(path: String, flags := {}, checkpoint := "", states := {}) -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.flags.merge(flags, true)
	Game.checkpoint_id = checkpoint
	Game.objective = ""
	Game.level_states = states
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	place = load(path).instantiate()
	add_child(place)
	await ticks(4)
	place.player.invulnerable = true

func close() -> void:
	Story.stop()
	place.queue_free()
	await ticks(2)
	Game.reached = []
	Game.level_states = {}
	Game.checkpoint_id = ""
	Game.objective = ""
	Game.flags = {warden_truce = false, revealed = false}

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_kept_places.json"
	SaveFile.erase()
	await _bosses()
	await _rooms()
	await _half_way()
	await _charts()
	SaveFile.erase()
	SaveFile.path = old
	return bad

## The level wakes a boss itself. A zone that says it already runs would stop it.
func _bosses() -> void:
	await open("res://tests/arena.tscn")
	var fight := EncounterZone.new()
	fight.trigger = EncounterZone.Trigger.MANUAL
	fight.add_child(load("res://enemies/foreman.tscn").instantiate())
	fight.position = Vector3(0, 0, -200)
	place.add_child(fight)
	fight.start()
	check(fight.running and fight.save_state() == null, "a boss fight is saved as running: its level never wakes the boss after a reload")
	await close()

## Every room keeps its own answer, and gives back a player who can stand and walk where they are put.
func _rooms() -> void:
	for id: String in ROOMS:
		if not ResourceLoader.exists("res://puzzles/%s/%s.tscn" % [id, id]):
			continue
		await open("res://tests/arena.tscn")
		var room := PuzzleRoom.new()
		room.name = "Puzzle_" + id
		room.id = id
		room.position = Vector3(0, 300, 0)
		var inner := load("res://puzzles/%s/%s.tscn" % [id, id]).instantiate() as QuietPuzzle
		room.size = inner.size
		inner.free()
		place.add_child(room)
		var save: Checkpoint = room.get_node("Solved")
		var spot := save.spawn_transform()
		place.player.global_transform = spot
		await ticks(40)
		check(not save.used, "%s: saved before it was solved" % id)
		check(place.player.global_position.distance_to(spot.origin) < 0.5, "%s: the player is put where there is no floor or no room: %s" % [id, place.player.global_position - room.position])
		Game.set_flag("puzzle_" + id)
		await ticks(5)
		check(save.used and Game.checkpoint_id == save.save_key(), "%s: solving it is not kept" % id)
		await close()

## Saved while the boat still glides, the train still rolls.
func _half_way() -> void:
	await open("res://tests/arena.tscn")
	for row: Array in [["locks", {boat = 4, water = [2, 0, 1]}], ["railway", {sent = [[0, 0], [2, 2], [1, 1]], set_to = [0, 0, 0]}], ["switchyard", {cells = ["S1", "W0", "M0"]}]]:
		var p := load("res://puzzles/%s/%s.tscn" % [row[0], row[0]]).instantiate() as QuietPuzzle
		p.position = Vector3(0, 300, 0)
		place.add_child(p)
		p.load_state(JSON.parse_string(JSON.stringify({solved = false, hints = 0, places = {}, more = row[1]})))
		await ticks(2)
		check(p.is_solved, "%s: saved in its last move, it stands right and unsolved after a reload" % row[0])
		p.queue_free()
		await ticks(2)
	await close()

## The charts have no room of their own.
func _charts() -> void:
	await open("res://levels/kettle/kettle.tscn")
	for i in 600:
		if place.get(&"settled"):
			break
		if Story.in_cutscene:
			Story.stop()
		await ticks(1)
	var save := place.find_child("Solved", true, false) as Checkpoint
	check(save != null, "the charts have no save of their own")
	if save:
		var spot := save.spawn_transform()
		place.player.place(spot)
		await ticks(30)
		check(place.player.global_position.distance_to(spot.origin) < 0.5, "at the charts the player is put where there is no floor or no room: %s" % (place.player.global_position - spot.origin))
		check(not save.used, "the charts saved before they were solved")
		Game.set_flag(&"puzzle_charts")
		await ticks(5)
		check(save.used and Game.checkpoint_id == save.save_key(), "solving the charts is not kept")
	await close()
