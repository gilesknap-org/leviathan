extends "res://coop/tests/pair_back.gd"
# What Station Nine has more of except on Nightmare is there for both or for neither: from the start on Nightmare, and with every change
# of the difficulty.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_supplies.gd delay=40 loss=2 rooms=all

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
		Game.difficulty = Tuning.NIGHTMARE
		Game.start_level(THERE, 0)
	elif not _good(await _join(int(args[1])), "the guest is let in"):
		return
	_skip_scenes()
	if not await _in(THERE):
		return
	var more := _level.find_children("*", "Pickup", true, false).filter(func(p: Pickup) -> bool: return p.not_on_nightmare)
	_good(more.size() == 3, "there are %d of them" % more.size())
	var turns := [Tuning.NIGHTMARE, Tuning.STANDARD, Tuning.NIGHTMARE, Tuning.STORY]
	for turn in turns.size():
		var to: int = turns[turn]
		await _meet("before %d" % turn)
		if host and to != Game.difficulty:
			_good(Game.choose_difficulty(to), "chosen: %s" % Tuning.NAMES[to])
		_good(await _until(func() -> bool: return Game.difficulty == to, 5.0), "it is %s here" % Tuning.NAMES[to])
		await _secs(0.5)
		var seen := more.filter(func(p: Pickup) -> bool: return p.is_visible_in_tree()).size()
		_good(seen == (0 if to == Tuning.NIGHTMARE else more.size()), "on %s %d are to be seen" % [Tuning.NAMES[to], seen])
		await _meet("after %d" % turn)
	await _meet("end")
