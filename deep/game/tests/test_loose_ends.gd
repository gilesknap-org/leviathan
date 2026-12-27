extends Node
# Things a reload, a skip or a wait used to lose: Moss's own supplies on going back to a chapter, the ride and the bearing in the
# Garden, the hint and the wardens of the Engine, the sunrise on Topside, the voice in the wall of the Cisterns.

var bad: Array[String] = []
var place: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open(id: String, flags := {}, checkpoint := "", states := {}) -> void:
	Game.difficulty = Tuning.STANDARD
	Game.level_id = StringName(id)
	Game.flags = {warden_truce = false, revealed = false}
	Game.flags.merge(flags, true)
	Game.checkpoint_id = checkpoint
	Game.objective = ""
	Game.level_states = states
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = [id]
	place = load("res://levels/%s/%s.tscn" % [id, id]).instantiate()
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

## As after a death or a new start: the level afresh, from what is in the save.
func again() -> void:
	var data := SaveFile.read()
	var id := String(place.level_id)
	await close()
	await open(id, data.flags, data.checkpoint, data.level_states)

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_loose_ends.json"
	SaveFile.erase()
	await _chapters()
	await _garden()
	await _hint()
	await _wardens()
	await _sunrise()
	await _wall()
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _chapters() -> void:
	const FIRST := &"l1_station"
	Game.new_game(Tuning.STANDARD)
	await _settle()
	Game.loadout = Loadout.from_dict({weapons = ["spanner"], injectors = 1})
	Game.level_states["coop"] = {weapons = ["spanner"], injectors = 2.0, reserve = {rivets = 7.0}}
	Game.start_level(FIRST)
	await _settle()
	# Much later
	var late := {weapons = ["spanner", "rivet_gun", "grapple"], loaded = {rivet_gun = 12.0}, reserve = {rivets = 60.0}, injectors = 3.0}
	for older: bool in [false, true]:
		Game.loadout = Loadout.from_dict(late)
		Game.level_states["coop"] = late.duplicate(true)
		if older:
			Game.level_starts[String(FIRST)].erase("other")
		Game.replay_level(FIRST)
		await _settle()
		Coop.people.recall()
		var moss := Coop.people.theirs
		check(moss.weapons == ([&"spanner"] as Array[StringName]), "the first chapter again: Moss has %s" % [moss.weapons])
		var had := [1, 0] if older else [2, 7]
		check([moss.injectors, moss.reserve.get(&"rivets", 0)] == had, "the first chapter again%s: Moss has %d injectors and %s rivets" % [" from an older save" if older else "", moss.injectors, moss.reserve.get(&"rivets", 0)])
	Game.level.queue_free()
	await ticks(2)
	Game.level_starts = {}

func _settle() -> void:
	for i in 5:
		await get_tree().process_frame
	while Game.is_busy():
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame

func _garden() -> void:
	await open("garden", {garden_seen = true, garden_light = true, garden_water = true, puzzle_duet = true, garden_whole = true}, "Play/NearShelf")
	var strider: GardenStrider = place.get(&"strider")
	var who := place.player
	who.place(strider.global_transform.translated(Vector3.UP * 0.2))
	await ticks(150)
	check(strider.moving and strider.at_far, "the strider does not set off with somebody on its back")
	check(who.objective().global_position.z < -200.0, "on the way over, the bearing leads back to z = %d" % who.objective().global_position.z)
	# All but the last metre of the ride
	strider.along = strider.length() - 1.0
	await ticks(3)
	who.place(strider.global_transform.translated(Vector3.UP * 0.2))
	for i in 600:
		await ticks(1)
		if not strider.moving:
			break
	check(not strider.moving and strider.riding(), "the ride does not end with its passenger aboard: %s from it" % strider.to_local(who.global_position))
	await ticks(360)
	check(not strider.moving and strider.at_far, "whoever stays aboard for six seconds is carried back")
	check(who.objective().global_position.z < -220.0, "on the far side the bearing leads back to z = %d" % who.objective().global_position.z)
	# Off, and on again, is asking for the way back
	who.place(Transform3D(Basis.IDENTITY, Vector3(0, -3.8, -221)))
	await ticks(60)
	check(who.objective().global_position.z < -220.0, "off the strider, the bearing leads back to z = %d" % who.objective().global_position.z)
	Game.checkpoint_id = "Play/FarShelf"
	Game.save()
	who.place(strider.global_transform.translated(Vector3.UP * 0.2))
	await ticks(150)
	check(strider.moving and not strider.at_far, "nobody can ride back")
	await again()
	check(place.player.global_position.z < -215.0, "the test does not come back to the far shelf")
	await ticks(30)
	check(place.player.objective().global_position.z < -220.0, "loaded on the far shelf, the bearing leads back to z = %d" % place.player.objective().global_position.z)
	# On the near side it is the strider one needs
	place.player.place(Transform3D(Basis.IDENTITY, Vector3(0, -3.8, -130.5)))
	await ticks(30)
	check(absf(place.player.objective().global_position.z + 139.0) < 1.0, "on the near side the bearing leads to z = %d" % place.player.objective().global_position.z)
	await close()

func _hint() -> void:
	await open("l5_engine", {l5_seen = true, l5_feed_1 = true, l5_feed_2 = true, l5_feed_3 = true, l5_brood_dead = true}, "Play/DrillDeck")
	var words: EngineWords = place.get(&"words")
	words.begin()
	for word: StringName in EngineWords.ORDER:
		words._turn(EngineWords.ORDER.find(word))
		words._still = EngineWords.SHOW_NEXT + 0.1
		await ticks(4)
		var notes := Phrases.notes(word)
		check(words.chime._hint == EngineVoice.NOTES.find(notes[0]), "%s: no hint after a long wait" % word)
		await ticks(20)
		words.chime.strike(EngineVoice.NOTES.find(notes[0]))
		await ticks(4)
		check(words.chime._hint == -1 or notes[1] == EngineVoice.NOTES[words.chime._hint], "%s: the hint stays on the note just played" % word)
	await close()

func _wardens() -> void:
	await open("l5_engine", {l5_seen = true, l5_feed_1 = true, l5_feed_2 = true, l5_feed_3 = true, warden_truce = true}, "Play/RingEdge")
	place.call(&"_call_allies", "RingAlly", place.get_node("Play"))
	var allies: Array = place.get(&"_allies")
	var fallen := 1
	(allies[0] as Enemy).take_hit(Hit.make(9999.0, &"blast", null, (allies[0] as Enemy).global_position, Vector3.UP))
	var living := allies.size() - fallen
	check(living >= 2, "too few wardens for this test: %d" % allies.size())
	place.call(&"_brood_dead")
	(place.get_node("Play/DrillDeck") as Checkpoint).activate()
	await ticks(4)
	# Once before the answer, once after it
	for answered: bool in [false, true]:
		await again()
		if answered:
			Game.set_flag(&"l5_answered")
			(place.get_node("Play/DrillDeck") as Checkpoint).activate()
			await again()
		place.call(&"_aboard")
		check(int(Game.flag(&"wardens_saved")) == living, "%d wardens lived, and after loading %s the answer %d are counted" % [living, "after" if answered else "before", int(Game.flag(&"wardens_saved"))])
	await close()

func _sunrise() -> void:
	await open("topside", {topside_rope = true})
	var room: Node3D = place.find_child("Puzzle_lens", true, false)
	place.player.place(Transform3D(Basis.IDENTITY, room.to_global(Vector3(0, 0.1, -1.6))))
	await ticks(30)
	Game.set_flag(&"puzzle_lens")
	await ticks(60)
	check(bool(SaveFile.read().flags.get("puzzle_lens", false)), "the lens is not kept when it is solved")
	await again()
	check((place.get_node("Play/Lens") as TopsideLens).indoors(), "the test does not come back to the lamp room")
	await ticks(120)
	var light: TopsideLight = place.get(&"light")
	check(light.turned == 0.0, "loaded in the lamp room, the sun has turned with nobody watching")
	place.player.place((place.find_child("PlayerStart", true, false) as Node3D).global_transform)
	await ticks(60 * 14)
	check(light.turned > 0.0 and light.turned < 1.0, "out of the lamp room after loading, the shadows do not move: %.2f" % light.turned)
	await ticks(60 * 15)
	check(light.turned == 1.0, "the sun stops half-way: %.2f" % light.turned)
	await again()
	check((place.get(&"light") as TopsideLight).turned == 1.0, "a sunrise that was seen is taken back")
	await ticks(60 * 14)
	check((place.get(&"light") as TopsideLight).turned == 1.0, "a sunrise that was seen comes again")
	# As saved further on before it was kept
	Game.flags.erase("topside_turned")
	Game.checkpoint_id = "Play/%s" % place.get_node("Play").get_children().filter(func(n: Node) -> bool: return n is Checkpoint)[0].name
	Game.save()
	await again()
	check((place.get(&"light") as TopsideLight).turned == 1.0, "a save from further on has the sun back where it was")
	await close()

func _wall() -> void:
	await open("l3_cisterns")
	Story.cutscene(&"cs_lab")
	await ticks(10)
	Story.line_started.emit(&"lab_07")
	await ticks(4)
	check(_in_the_wall() == 1, "the seventh line does not come out of the wall")
	Story._player.abort()
	await ticks(10)
	check(not Story.in_cutscene, "the scene is not left")
	check(_in_the_wall() == 0, "the voice in the wall goes on after the scene is skipped")
	await close()

func _in_the_wall() -> int:
	return place.get_node("Play/Wall").find_children("*", "AudioStreamPlayer3D", true, false).filter(func(v: AudioStreamPlayer3D) -> bool: return v.bus == &"Voice" and not v.is_queued_for_deletion()).size()
