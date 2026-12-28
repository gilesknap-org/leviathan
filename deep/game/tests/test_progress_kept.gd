extends Node
# Checkpoints save once. What is won afterwards, a long way from the next one, is saved by the level itself, and the
# objective in that save is the one that comes next.

const PLAY := "res://levels/%s/%s.tscn"

var bad: Array[String] = []
var place: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open(id: String, flags: Dictionary, stop: String, states := {}) -> void:
	SaveFile.erase()
	Game.difficulty = Tuning.STANDARD
	Game.level_id = StringName(id)
	Game.flags = {warden_truce = false, revealed = false}
	Game.flags.merge(flags, true)
	Game.objective = ""
	Game.level_states = states
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = [id]
	place = load(PLAY % [id, id]).instantiate()
	Game.checkpoint_id = _key(stop)
	add_child(place)
	await ticks(6)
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

func _key(stop: String) -> String:
	return "Play/" + stop

## The save as it stands: does it have this flag, does it lead back to this checkpoint, does it say this?
func saved(flag: String, stop := "", says := "") -> void:
	var data := SaveFile.read()
	check(bool(data.flags.get(flag, false)), "%s: '%s' is won and not in the save" % [place.level_id, flag])
	if stop:
		check(String(data.checkpoint).ends_with(stop), "%s: after '%s' one comes back to '%s', not to %s" % [place.level_id, flag, data.checkpoint, stop])
	if says:
		var told: String = data.level_states.get(String(place.level_id), {}).get("objective", "")
		check(told == says, "%s: saved after '%s', the objective is '%s'" % [place.level_id, flag, told])

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_progress_kept.json"
	await _station()
	await _workings()
	await _heights()
	await _fever()
	await _bore("BoreMouth", "Bore1", "BoreSave")
	await _bore("BoreSave", "Bore2", "BoreSave2")
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _station() -> void:
	var flags := {l1_inside = true, l1_armed = true, l1_hub = true, l1_dorms = true, l1_shop = true, l1_sump = true, l1_tunnel = true, l1_second = true,
		l1_breakers = true, l1_power = true, l1_awake = true, l1_pumps_clear = true, puzzle_boiler = true, l1_shaft = true}
	var before := "Go through the shaft door and follow the voice"
	await open("l1_station", flags, "CheckGallery", {l1_station = {objective = before}})
	check(Game.objective == before, "Station Nine: on the stairs of the shaft it says '%s'" % Game.objective)
	place.player.global_position = Vector3(0, -23.9, -98)
	await ticks(20)
	saved("l1_gallery", "CheckLift", "Take the lift down")
	await close()
	# A save made at the lift before it said so
	flags.l1_gallery = true
	await open("l1_station", flags, "CheckLift", {l1_station = {objective = before, zones = {LiftStation = true}}})
	await ticks(20)
	check(Game.objective == "Take the lift down", "Station Nine: back at the lift it says '%s'" % Game.objective)
	await close()

func _workings() -> void:
	await open("l2_workings", {l2_seen_yard = true, puzzle_switchyard = true, l2_pump_seen = true}, "CheckPump")
	place._seen_zones["ZoneYard"] = true
	# Whoever comes from there has had this fight
	(place.get_node("Play/FightPump") as EncounterZone).done = true
	Game.set_flag(&"l2_fuse_sump")
	await ticks(2)
	var on := get_tree().get_nodes_in_group(&"objective").filter(func(m: ObjectiveMarker) -> bool: return m.active and place.is_ancestor_of(m))
	check(on.size() == 1 and on[0].name == &"BearingBoard", "the Workings: with a fuse in hand the bearing leads to %s" % [on])
	place.player.global_position = Vector3(1.6, 0.1, 25.6)
	await ticks(10)
	saved("l2_fuse_sump", "CheckOffice", "Take the fuse to the lift")
	check(not SaveFile.read().flags.get("l2_fitted_sump", false), "the Workings: the save on the way in has the fuse fitted")
	# The first wave is not in yet, and nobody fights: that is no moment to save
	var yard: EncounterZone = place.get_node("Play/FightYard1")
	check(yard.running and not Game.in_combat(), "the Workings: the yard fight is not between two waves")
	Game.set_flag(&"between_waves")
	place.keep_progress()
	check(not SaveFile.read().flags.get("between_waves", false), "saved between two waves of a fight")
	yard._complete()
	await ticks(240)
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	await ticks(60)
	place.call(&"_fit")
	await ticks(60)
	saved("l2_fitted_sump", "CheckFitEast", "Find two more fuses")
	(place.get_node("Play/FightForeman") as EncounterZone)._complete()
	await ticks(60)
	saved("l2_foreman_dead", "CheckFloor", "Take the lift down")
	await close()

func _heights() -> void:
	await open("heights", {heights_seen = true, heights_seen_sea = true}, "CheckLake")
	Game.set_flag(&"heights_token_golf")
	await ticks(60)
	saved("heights_token_golf", "CheckLake", "Find two more tokens")
	Game.set_flag(&"heights_token_lake")
	Game.set_flag(&"heights_token_arcade")
	(place.get_node("Play/Parade") as HeightsParade)._finish()
	await ticks(60)
	saved("heights_parade_done", "", "Go back down the stairs to the Kettle")
	await close()

func _fever() -> void:
	await open("l4_fever", {warden_truce = true, l4_hub = true}, "DockSave")
	var level := place as Object
	var there := func(id: String) -> void:
		var zone: Zone = place.find_child(id, true, false)
		level.call(&"_on_zone", zone, false)
	there.call("Nursery")
	check(Game.objective.begins_with("Go quietly"), "the Fever: back in the nursery it says '%s'" % Game.objective)
	there.call("Hall")
	check(Game.objective.begins_with("Heal the gardens"), "the Fever: back in the hall it still says '%s'" % Game.objective)
	Game.set_flag(&"l4_canal")
	await ticks(260)
	saved("l4_canal", "DockSave", "Heal two more areas. Two lamps are still amber")
	there.call("Hall")
	check(Game.objective.begins_with("Heal two more"), "the Fever: back in the hall with one place healed it says '%s'" % Game.objective)
	Game.set_flag(&"l4_garden")
	Game.set_flag(&"l4_nursery")
	await ticks(260)
	place.player.global_position = Vector3(14, 0.3, 21)
	await ticks(40)
	check(bool(Game.flag(&"l4_lamps")), "the Fever: the hall is not attacked")
	saved("l4_nursery", "HallFloor")
	check(not SaveFile.read().flags.get("l4_lamps", false), "the Fever: the save before the siege has it begun")
	await close()

## The save after a fight in the bore, crossed between two waves of that fight.
func _bore(from: String, id: String, stop: String) -> void:
	var done := {warden_truce = true}
	for flag: String in ["l4_hub", "l4_garden", "l4_canal", "l4_nursery", "l4_lamps", "l4_gate", "l4_bore"]:
		done[flag] = true
	await open("l4_fever", done, from)
	var fight: EncounterZone = place.get_node("Play/" + id)
	var point: Checkpoint = place.get_node("Play/" + stop)
	var won := func() -> bool: return SaveFile.read().level_states.get("l4_fever", {}).get("items", {}).has("Play/" + id)
	fight.start()
	place.player.global_position = point.spawn_transform().origin + Vector3.UP * 0.1
	await ticks(10)
	check(fight.running and not Game.in_combat(), "the Fever: %s is not between two waves" % id)
	saved("l4_bore", "/" + stop)
	check(not won.call(), "the Fever: %s is won in the save before its end" % id)
	# On past it, and only then is the fight over
	place.player.global_position += Vector3(0, 0.5, -7)
	fight._complete()
	await ticks(60)
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.hostile_to_player():
			e.queue_free()
	await ticks(60)
	saved("l4_bore", "/" + stop)
	check(won.call(), "the Fever: whoever crosses %s between two waves has %s to win again" % [stop, id])
	await close()
