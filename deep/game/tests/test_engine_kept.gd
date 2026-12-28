extends Node
# Reloads of the Engine: nothing won is lost, and nothing is left that cannot be finished.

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
	SaveFile.path = "user://test_engine_kept.json"
	SaveFile.erase()
	await _engine()
	SaveFile.erase()
	SaveFile.path = old
	return bad

func allies() -> Array:
	return place.find_children("*", "Warden", true, false).filter(func(w: Warden) -> bool: return w.alive and not w.is_queued_for_deletion())

func _engine() -> void:
	const ENGINE := "res://levels/l5_engine/l5_engine.tscn"
	var feeds := {l5_seen = true, l5_feed_1 = true, l5_feed_2 = true, l5_feed_3 = true}
	# All feeds shut, the ring's edge used long ago
	await open(ENGINE, feeds, "Play/Lookout", {l5_engine = {items = {"Play/RingEdge": true}}})
	place.call(&"_wake_brood")
	await ticks(2)
	check(Game.checkpoint_id == "Play/RingEdge", "the Brood Mother wakes and two feeds and four fights are not kept: %s" % Game.checkpoint_id)
	await close()
	# She is dead, the last of her young was still falling when the deck saved
	await open(ENGINE, feeds.merged({l5_brood_dead = true}), "Play/DrillDeck")
	await ticks(3)
	check(not is_instance_valid(place.get(&"brood")), "the Brood Mother is back after a reload")
	check(place.get(&"fight").done, "her fight is open again after a reload")
	check(Game.objective == "Go to the wound", "objective after a reload on the deck: " + Game.objective)
	await close()
	# One of the two on the shelf has fallen
	await open(ENGINE, feeds.merged({warden_truce = true}), "Play/NorthLedge")
	check(allies().size() == 2, "on the shelf stand %d of 2" % allies().size())
	allies()[0].take_hit(Hit.make(99999.0, &"blast", null, Vector3.ZERO, Vector3.UP))
	await ticks(2)
	var after := Game.flags.duplicate(true)
	await close()
	await open(ENGINE, after, "Play/NorthLedge")
	check(allies().size() == 1, "one of two fell on the shelf, and after a reload %d stand there" % allies().size())
	check(place.call(&"_living") == 1, "and %d of them are counted for the ending" % place.call(&"_living"))
	await close()
	# Out in the sun
	await open(ENGINE, feeds.merged({l5_brood_dead = true, l5_pulled = true, l5_answered = true, l5_out = true}), "Play/SunOut")
	check(not place.get(&"escape").running, "the sea comes up again under a player who is already out")
	check(Game.objective == "Take the rope down to the Nellie", "objective after a reload in the sun: " + Game.objective)
	await close()
	# The slab goes up without anyone on it
	await open(ENGINE, feeds.merged({l5_brood_dead = true, l5_answered = true}), "Play/HallOut")
	var slab: EngineRaft = place.find_child("Slab", true, false)
	slab.go()
	place.get(&"escape").set_physics_process(false)
	await ticks(60 * 22)
	check(not slab.at_end or slab.moving, "the slab stays at the top without its passenger")
	await close()
	# The first sight of her, for a player put back on the balcony
	await open(ENGINE, {}, "Play/Lookout", {l5_engine = {items = {"Play/Lookout": true}, zones = {Threshold = true}}})
	await ticks(20)
	check(Game.flag(&"l5_seen"), "put back on the balcony before the scene there, it never plays")
	await close()
