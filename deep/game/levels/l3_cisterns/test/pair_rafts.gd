extends "res://levels/l3_cisterns/test/rafts_stage.gd"
# Host and guest swim at the same raft from opposite sides at once, each in their own game. rooms=<rafts>[+<ways>], with commas. See rafts.gd.

var host := false
var _folder := ""
var _met := 0

func _until(what: Callable, longest: float) -> bool:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < longest * 1000.0:
		if what.call():
			return true
		await get_tree().process_frame
	return false

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	_folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	Settings.volatile = true
	Game.level_paths = {&"l1_station": LEVEL, &"induction": LEVEL}
	if host:
		Coop.open_game(int(args[1]))
		await _until(func() -> bool: return Coop.link.other != 0, 60.0)
		Game.new_game(Tuning.STANDARD)
	else:
		for attempt in 20:
			Coop.join("127.0.0.1:%d" % int(args[1]))
			if await _until(func() -> bool: return Coop.active, 3.0):
				break
	if not await _until(func() -> bool: return Coop.together() and Coop.tale.settled() and not Coop.tale._awaits() and not Game.is_busy() and Game.level is Level, 90.0):
		print("FAIL %s: not together in the level" % args[0])
		return
	_take_over()
	print("ok   %s is in %s as %s" % [args[0], level.scene_file_path.get_file(), player.get_script().get_global_name()])
	var ways := args[2].get_slice("+", 1) if "+" in args[2] else "jump,push,under"
	for id: String in args[2].get_slice("+", 0).split(","):
		await _raft(level.get_node("Play/" + id) as CisternRaft, ways.split(","), 0 if host else 4)
	print("%s %s: %d good, %d bad, %d from where there is only rock" % ["FAIL" if bad or not good else "ok  ", args[0], good, bad, rock])
	await _meet()

## Both begin each try together, by the same water.
func _set_tide(tide: String) -> void:
	await _meet()
	await _off_it()
	WorldFx.current.time = TIDES[tide]
	# A beat already on its way still tells of the water before
	await get_tree().create_timer(0.3).timeout
	WorldFx.current.time = TIDES[tide]

func _meet() -> void:
	_met += 1
	FileAccess.open(_folder.path_join("raft_%d_%s" % [_met, "host" if host else "guest"]), FileAccess.WRITE).store_string("x")
	if not await _until(func() -> bool: return FileAccess.file_exists(_folder.path_join("raft_%d_%s" % [_met, "guest" if host else "host"])), 30.0):
		print("FAIL the other never came to try %d" % _met)

## Only the host's enemies are real.
func _tick() -> void:
	if host:
		await super()
	else:
		await get_tree().physics_frame
