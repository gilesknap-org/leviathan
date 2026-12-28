extends Node
# Station Nine's first fights: no host in the common room for somebody with only a spanner, a save close before each
# fight a breaker or the gun brings on, nobody back from a death with too little to fight on, and more to be had in the
# pump hall than on Nightmare.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func begin(weapons: Array[StringName], difficulty := Tuning.STANDARD) -> Level:
	Game.difficulty = difficulty
	Game.flags = {}
	Game.checkpoint_id = "none"
	Game.reached = ["l1_station"]
	Game.level_id = &"l1_station"
	Game.level_states = {}
	Game.loadout = Loadout.new()
	for w in weapons:
		Game.loadout.give_weapon(w)
	get_tree().change_scene_to_file("res://levels/l1_station/l1_station.tscn")
	await settled()
	return Game.level

func settled() -> void:
	for i in 40:
		await get_tree().physics_frame
	while Game.is_busy():
		await get_tree().physics_frame

func common() -> PackedStringArray:
	var zone := Game.level.find_child("CommonFight", true, false) as EncounterZone
	zone.start()
	return zone.waves

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_first_fights.json"
	SaveFile.erase()
	Settings.volatile = true
	await begin([&"spanner", &"rivet_gun"])
	check("host" in ",".join(common()), "with the gun the host stays away")
	await _supplies()
	var level := await begin([&"spanner"])
	check("host" not in ",".join(common()), "a host comes for somebody with only a spanner")
	# From the save to what brings the fight on
	for pair: Array in [["CheckCommon", "BreakerDorms"], ["CheckShop", "RivetGun"], ["CheckGantry", "BreakerShop"], ["CheckValves", "BreakerTunnel"]]:
		var save := level.find_child(pair[0], true, false) as Checkpoint
		var cause := level.find_child(pair[1], true, false) as Node3D
		check(save != null and save.global_position.distance_to(cause.global_position) < 20.0, "no save close before %s" % pair[1])
	level = await begin([&"spanner"])
	level.player.health = 4.0
	(level.find_child("CheckCommon", true, false) as Checkpoint).activate()
	check(level.player.health < 5.0, "passing that save heals")
	Game.retry()
	await settled()
	check(Game.level.player.health >= Game.RETRY.health, "back from a death with %.0f health" % Game.level.player.health)
	check(not Game.level_states.has("coop"), "a game for one has things for another player")
	# In a game for two the same goes for the other one, whose things are kept with the levels
	for difficulty: int in [Tuning.STANDARD, Tuning.NIGHTMARE]:
		Game.difficulty = difficulty
		Game.loadout.health = 4.0
		var other := Loadout.new()
		other.health = 4.0
		Game.level_states["coop"] = other.to_dict()
		SaveFile.write(Game.snapshot())
		Game.retry()
		await settled()
		var health: float = Game.level_states.coop.health
		check(health == (50.0 if difficulty == Tuning.NIGHTMARE else 75.0), "the other player is back from a death with %.0f health at difficulty %d" % [health, difficulty])
	Game.level_states.erase("coop")
	await _kits()
	SaveFile.erase()
	SaveFile.path = old
	Game.difficulty = Tuning.STANDARD
	Game.reached = []
	Game.flags = {}
	Game.level.queue_free()
	return bad

## What lies in the pump hall for the fight: on Nightmare less of it, also when the difficulty changes with one in there.
func _supplies() -> void:
	var level := await begin([&"spanner", &"rivet_gun"])
	for step: Array in [[Tuning.STANDARD, 60, 2], [Tuning.NIGHTMARE, 30, 1], [Tuning.STORY, 60, 2]]:
		Game.difficulty = step[0]
		await settled()
		var there := {rivets = 0, injector = 0}
		for p: Pickup in level.find_children("*Pump*", "Pickup", true, false):
			if p.visible and p.kind in there:
				there[p.kind] += p.amount
		check(there.rivets == step[1] and there.injector == step[2], "in the pump hall at difficulty %d: %s" % [step[0], there])
	Game.difficulty = Tuning.NIGHTMARE
	Game.loadout.reserve.rivets = 0
	level.player.global_position = (level.find_child("RivetsPump3", true, false) as Node3D).global_position
	await settled()
	check(Game.loadout.reserve.rivets == 0, "on Nightmare one picks up what is not there")

## A death gives what is needed to fight on, to both, and never a thing on top of a better save.
func _kits() -> void:
	const LOW := {health = 4.0, weapons = ["spanner", "rivet_gun", "breacher"], loaded = {rivet_gun = 3, breacher = 1}, reserve = {rivets = 5, shells = 0}}
	const FULL := {health = 90.0, weapons = ["spanner", "rivet_gun", "breacher"], loaded = {rivet_gun = 12, breacher = 2}, reserve = {rivets = 44, shells = 9}, injectors = 3}
	const BARE := {health = 4.0, weapons = ["spanner"]}
	# Health, injectors, rivets and shells in all
	for case: Array in [[Tuning.STORY, LOW, [75, 1, 40, 6]], [Tuning.STANDARD, LOW, [75, 1, 40, 6]], [Tuning.NIGHTMARE, LOW, [50, 0, 8, 1]],
			[Tuning.STANDARD, FULL, [90, 3, 56, 11]], [Tuning.NIGHTMARE, FULL, [90, 3, 56, 11]], [Tuning.STANDARD, BARE, [75, 1, 0, 0]]]:
		Game.difficulty = case[0]
		Game.loadout = Loadout.from_dict(case[1])
		Game.level_states["coop"] = case[1].duplicate(true)
		SaveFile.write(Game.snapshot())
		for turn in 2:
			Game.retry()
			await settled()
			var both := [Game.loadout, Loadout.from_dict(Game.level_states.coop)]
			for l: Loadout in both:
				var has := [int(l.health), l.injectors, int(l.loaded.get(&"rivet_gun", 0)) + int(l.reserve.rivets), int(l.loaded.get(&"breacher", 0)) + int(l.reserve.shells)]
				check(has == case[2], "death %d at difficulty %d, %s player: %s, not %s" % [turn + 1, case[0], "first" if l == both[0] else "other", has, case[2]])
	Game.level_states.erase("coop")
