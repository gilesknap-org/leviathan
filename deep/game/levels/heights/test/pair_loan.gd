extends "res://coop/tests/pair_back.gd"
# One is at the shooting gallery with the house's rivets while the other comes to a checkpoint: what is saved is the shooter's own.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/heights/test/pair_loan.gd delay=40 loss=2 rooms=guest+host
#   rooms=guest  the guest shoots     rooms=host  the host does

const HERE := &"heights"
const LOADED := 7
const RIVETS := 44
const FOUND := 5

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	calm = true
	if host:
		if not _good(Coop.open_game(int(args[1])) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		_what_station_nine_gave()
		Game.start_level(HERE)
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	for who in args[2].split("+"):
		if not await _in(HERE):
			return
		_player.invulnerable = true
		await _meet("begin " + who)
		await _loan(who == ("host" if host else "guest"), who, "CheckLake" if who == "guest" else "CheckGolf")
	await _meet("end")

func _own(kit: Dictionary) -> Array:
	return [int(kit.loaded.get("rivet_gun", -1)), int(kit.reserve.get("rivets", -1))]

func _loan(shoots: bool, who: String, check: String) -> void:
	var stall := _level.get_node("Play/GalleryGame") as HeightsGallery
	var mine := Game.loadout
	if shoots:
		mine.loaded[&"rivet_gun"] = LOADED
		mine.reserve[&"rivets"] = RIVETS
	_put(Vector3(32, 0.65, 27.2) if shoots else Vector3(28, 0.1, 0.6))
	await _secs(0.6)
	await _meet("ready " + who)
	if shoots:
		if host:
			stall.use(_player)
		else:
			Coop.people.use(stall)
	_good(await _until(func() -> bool: return stall.playing and stall._lent == shoots, 8.0), "a round begins, with the house's rivets for the %s only" % who)
	await _secs(1.0)
	if shoots:
		_good(int(mine.reserve.rivets) == 60, "%d of them" % int(mine.reserve.rivets))
		# As if fired
		mine.loaded[&"rivet_gun"] = 3
	await _meet("lent " + who)
	# Something to pick up at the shooter's feet
	if host:
		Pickup.drop(_level, (_player if shoots else _pal() as Node3D).global_position + Vector3.UP * 0.3, &"rivets", FOUND)
	await _secs(1.5)
	await _meet("found " + who)
	if not shoots:
		_put((_level.get_node("Play/" + check) as Node3D).global_position + Vector3.UP * 0.2)
	if host:
		_good(await _until(func() -> bool: return Game.checkpoint_id == "Play/" + check, 8.0), "the other comes to %s" % check)
	await _meet("there " + who)
	await _secs(0.8)
	_good(stall.playing, "while the round goes on")
	var own := [LOADED, RIVETS + FOUND]
	if host:
		var save := SaveFile.read()
		var kept := _own(save.loadout if shoots else save.level_states.coop)
		_good(kept == own, "saved for the %s, loaded and spare: %s; their own is %s" % [who, kept, own])
	else:
		var copy: Dictionary = Coop.tale._copy
		var kept := _own(copy.loadout if shoots else copy.level_states.coop) if copy else []
		_good(kept == own, "the same in the guest's copy: %s" % [kept])
	await _meet("saved " + who)
	if shoots:
		_put(Vector3(28, 0.1, 0.6))
	_good(await _until(func() -> bool: return not stall.playing, 8.0), "it ends when nobody is there")
	await _secs(0.4)
	if shoots:
		_good(_own(mine.to_dict()) == own and int(mine.reserve.rivets) == own[1], "and they have their own again: %s" % [_own(mine.to_dict())])
	await _meet("over " + who)
	if host:
		Game.retry()
	_good(await _until(func() -> bool: return Game.loadout != mine, 30.0), "back to the save")
	if await _in(HERE) and shoots:
		_good(_own(Game.loadout.to_dict()) == own, "with their own there too: %s" % [_own(Game.loadout.to_dict())])
	await _meet("back " + who)
