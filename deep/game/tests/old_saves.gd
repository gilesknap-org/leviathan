extends SceneTree
# Saves of games really played go on in this build: each is continued as the title does it, and the player has to stand in the level
# it names, on a floor, with their hands, and with nothing of what was won lost.
#   run.sh headless --fixed-fps 60 --script res://tests/old_saves.gd -- dir=<folder with *.json*>     none of them is written to
# Two players' saves are left to coop/tests/pair_saves.gd.

## In ticks. A save from before the opening was over sees it from the start, and that is a minute and a half.
const LONGEST := 9000

var _bad := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("dir="):
			dir = arg.trim_prefix("dir=")
	var game := root.get_node(^"Game")
	root.get_node(^"Settings").volatile = true
	var saves: GDScript = load("res://core/save_file.gd")
	var seen := 0
	for file in DirAccess.get_files_at(dir):
		if not file.contains(".json") or file.begins_with("save_coop"):
			continue
		seen += 1
		saves.path = "user://old_save.json"
		saves.erase()
		DirAccess.copy_absolute(dir.path_join(file), ProjectSettings.globalize_path(saves.path))
		var was: Dictionary = saves.read()
		await game.continue_game()
		var ticks := 0
		while ticks < LONGEST and (game.is_busy() or not game.level or not game.level.player or root.get_node(^"Story").in_cutscene or not game.level.player.motor.on_ground):
			await physics_frame
			ticks += 1
		check(file, ticks < LONGEST, "goes on in %s after %d ticks" % [was.level, ticks])
		if ticks >= LONGEST:
			continue
		for i in 120:
			await physics_frame
		check(file, String(game.level_id) == String(was.level), "the level is %s" % game.level_id)
		check(file, game.level.player.motor.on_ground and game.level.player.alive, "on a floor at %s" % game.level.player.global_position)
		check(file, game.checkpoint_id == was.checkpoint, "at its checkpoint '%s'" % game.checkpoint_id)
		check(file, was.checkpoint == "" or _near(game.level, was.checkpoint), "which is where the player stands")
		check(file, was.flags.keys().all(func(f: String) -> bool: return game.flags.has(StringName(f)) or game.flags.has(f)), "all %d flags are there" % was.flags.size())
		check(file, was.loadout.weapons.all(func(w: String) -> bool: return game.loadout.has_weapon(StringName(w))), "and its weapons %s" % [was.loadout.weapons])
		check(file, game.objective != "" or was.checkpoint == "", "it says what to do: '%s'" % game.objective)
	saves.erase()
	check("saves", seen > 0, "%d were tried" % seen)
	print("FAILED %d" % _bad if _bad else "ALL PASSED")
	await load("res://tests/tidy.gd").up(self)
	quit(1 if _bad else 0)

## A checkpoint that has another name now would put them at the start of the level without a word.
func _near(level: Node, key: String) -> bool:
	for stop: Node in get_nodes_in_group(&"checkpoint"):
		if level.is_ancestor_of(stop) and stop.save_key() == key:
			return level.player.global_position.distance_to(stop.spawn_transform().origin) < 4.0
	return false

func check(file: String, ok: bool, what: String) -> void:
	print("%s %s: %s" % ["ok  " if ok else "FAIL", file, what])
	_bad += int(not ok)
