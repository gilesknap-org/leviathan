extends Node
# A save of two really played goes on in this build: the host carries on with it, and both have to stand in its level, with their
# hands, and with nothing of what was won lost.
#   SAVE=<folder with save_coop.json*> run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_saves.gd delay=40 loss=2 most=300 rooms=save_coop.json

var host := false

func play(args: PackedStringArray) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	host = args[0] == "host"
	var from := OS.get_environment("SAVE").path_join(args[2])
	Settings.volatile = true
	var was := {}
	if host:
		if not _good(DirAccess.copy_absolute(from, ProjectSettings.globalize_path(CoopTale.SAVE)) == OK, "the save is there: %s" % from):
			return
		if not _good(Coop.open_game(int(args[1])).is_empty() and await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		SaveFile.path = CoopTale.SAVE
		was = SaveFile.read()
		Game.continue_game()
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	if not _good(await _until(_both, 150.0), "both are in the level: %s" % Game.level_id):
		return
	_good(await _until(func() -> bool: return not Story.in_cutscene and _me().controlled and _me().motor.on_ground, 60.0), "with their hands, on a floor at %s" % _me().global_position)
	await get_tree().create_timer(5.0).timeout
	_good(_both() and _me().alive and Coop.people.partner != null, "and are still there after a while")
	_good(Game.objective != "", "it says what to do: '%s'" % Game.objective)
	if host:
		_good(String(Game.level_id) == String(was.level) and Game.checkpoint_id == was.checkpoint, "it is %s, '%s'" % [Game.level_id, Game.checkpoint_id])
		_good(was.flags.keys().all(func(f: String) -> bool: return Game.flags.has(f) or Game.flags.has(StringName(f))), "all %d flags are there" % was.flags.size())
		_good(was.loadout.weapons.all(func(w: String) -> bool: return Game.loadout.has_weapon(StringName(w))), "and its weapons %s" % [was.loadout.weapons])
	# Whoever is through first stays until the other is too: a game that ends takes the partner away
	var through := OS.get_environment("XDG_DATA_HOME").get_base_dir().path_join("through_%d")
	FileAccess.open(through % int(host), FileAccess.WRITE).close()
	await _until(func() -> bool: return FileAccess.file_exists(through % int(not host)), 60.0)

func _me() -> Player:
	return (Game.level as Level).player

func _both() -> bool:
	return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and is_instance_valid(Game.level) and is_instance_valid(_me())

func _join(port: int) -> bool:
	for i in 20:
		Coop.join("127.0.0.1:%d" % port)
		if await _until(func() -> bool: return Coop.active, 3.0):
			return true
	return false

func _until(what: Callable, longest: float) -> bool:
	var from := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > longest * 1000.0:
			return false
		await get_tree().process_frame
	return true

func _good(ok: bool, what: String) -> bool:
	print(("ok   " if ok else "FAIL ") + what)
	return ok
