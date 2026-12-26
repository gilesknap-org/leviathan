extends Node
# Station Nine's first fights: no host in the common room for somebody with only a spanner, a save close before each
# fight a breaker or the gun brings on, and nobody back from a death with too little health to go on.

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
	await begin([&"spanner"], Tuning.NIGHTMARE)
	check("host" in ",".join(common()), "on Nightmare the host stays away")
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
	check(Game.level.player.health >= Game.RETRY_HEALTH, "back from a death with %.0f health" % Game.level.player.health)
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
		check(health == (4.0 if difficulty == Tuning.NIGHTMARE else Game.RETRY_HEALTH), "the other player is back from a death with %.0f health at difficulty %d" % [health, difficulty])
	SaveFile.erase()
	SaveFile.path = old
	Game.difficulty = Tuning.STANDARD
	Game.reached = []
	Game.flags = {}
	Game.level.queue_free()
	return bad
