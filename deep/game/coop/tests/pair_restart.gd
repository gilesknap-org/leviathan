extends "res://coop/tests/pair_back.gd"
# A real save of two that stands beyond the Workings: the host carries on with it from the menu, both go back to the title, and the
# host starts the Workings again under Chapters. Both are at their very start with what they carried then, nothing there was ever done,
# and the later chapter stays open. Then up to the Kettle by the car and down again, and the later chapter once more.
#   SAVE=<folder with save_coop.json> run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_restart.gd delay=40 loss=2 most=600 rooms=carry+title+restart+car+title+later
#   OUT=<folder>  the save as it is after `carry`, `restart` and `later` is left there, for another build to read

const LATER := &"l3_cisterns"
## In the cabin they come with: reached by standing there.
const FIRST := "CheckCar"
const GONE := ["puzzle_switchyard", "puzzle_post_2"]

var was := {}

func play(args: PackedStringArray) -> void:
	host = args[0] == "host"
	folder = OS.get_environment("XDG_DATA_HOME").get_base_dir()
	var from := OS.get_environment("SAVE").path_join("save_coop.json")
	was = SaveFile.upgrade(JSON.parse_string(FileAccess.get_file_as_string(from)))
	Settings.volatile = true
	calm = true
	var port := int(args[1])
	if host:
		if not _good(DirAccess.copy_absolute(from, ProjectSettings.globalize_path(CoopTale.SAVE)) == OK, "the save is there"):
			return
		if not _good(Coop.open_game(port) == "", "the host opens a game"):
			return
		if not _good(await _until(func() -> bool: return Coop.link.other != 0, 60.0), "somebody joins"):
			return
		Game.to_scene(Game.TITLE_SCENE)
	elif not _good(await _join(port), "the guest is let in"):
		return
	_skip_scenes()
	for part_ in args[2].split("+"):
		await _meet("begin %s %d" % [part_, retries])
		if await call("act_" + part_, port) == false:
			_good(false, "%s came to its end" % part_)
			return
	await _meet("end")

## Press what is written there, as with the mouse.
func _click(text: String) -> bool:
	var found: Array = []
	var there := func() -> bool:
		found.assign(get_tree().root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
			return b.text.contains(text) and b.is_visible_in_tree() and not b.disabled))
		return not Game.is_busy() and not found.is_empty()
	if not _good(await _until(there, 40.0), "the menu has '%s'" % text):
		return false
	(found[-1] as Button).pressed.emit()
	await get_tree().create_timer(0.6).timeout
	return true

func _arrive(id: StringName) -> bool:
	if not _good(await _until(func() -> bool: return _both() and Coop.tale.begun() and Game.level_id == id and not Story.in_cutscene, 150.0), "both are in %s: %s" % [id, Game.level_id]):
		return false
	_take_over()
	_hands(false)
	return _good(await _until(func() -> bool: return _player.controlled and _player.is_on_floor(), 40.0), "with their hands, on a floor: %s" % _here())

## A save has the host's things and the guest's apart.
func _carries(hosts: Dictionary, guests: Dictionary, when: String) -> void:
	var want := hosts if host else guests
	var have := Game.loadout.to_dict()
	for key: String in ["weapons", "upgrades", "reserve", "loaded", "injectors", "amber", "flares", "keys"]:
		_good(_text(have.get(key)) == _text(want.get(key)), "%s, %s: %s, in the save %s" % [when, key, _text(have.get(key)), _text(want.get(key))])

func _text(value: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(value)), "", true)

func _leave_copy(called: String) -> void:
	var out := OS.get_environment("OUT")
	if host and out:
		DirAccess.make_dir_recursive_absolute(out.path_join(called))
		_good(DirAccess.copy_absolute(ProjectSettings.globalize_path(CoopTale.SAVE), out.path_join(called).path_join("save_coop.json")) == OK, "the save is kept: %s" % called)

func act_carry(_port: int) -> bool:
	if host and not await _click("Continue: "):
		return false
	if not await _arrive(StringName(was.level)):
		return false
	_good(Game.checkpoint_id == was.checkpoint, "at the checkpoint %s" % Game.checkpoint_id)
	_carries(was.loadout, was.level_states.coop, "goes on")
	var lost: Array = was.flags.keys().filter(func(f: String) -> bool: return str(Game.flag(StringName(f))) != str(was.flags[f]))
	_good(lost.is_empty(), "all %d flags are as they were, but %s" % [was.flags.size(), lost])
	await _side_by_side("after Continue")
	if host:
		Game.save()
	_leave_copy("carried")
	await _meet("carried")
	return true

## Back to the title, still joined, as from the pause menu.
func act_title(_port: int) -> bool:
	retries += 1
	if host:
		Coop.tale.go_home()
	return _good(await _until(func() -> bool: return Game.level == null and not Game.is_busy(), 40.0), "both have left") and _good(Coop.active, "and are still joined")

func act_restart(_port: int) -> bool:
	if host and not (await _click("Chapters") and await _click("The Workings") and await _click("Restart chapter")):
		return false
	if not await _arrive(STORY):
		return false
	var start: Dictionary = was.level_starts.l2_workings
	_carries(start.loadout, start.other, "again")
	_good(Game.checkpoint_id in ["", FIRST], "at no later checkpoint: '%s'" % Game.checkpoint_id)
	var begins := (_level.find_child("PlayerStart", true, false) as Node3D).global_position
	_good(_player.global_position.distance_to(begins) < 4.0, "at the very start: %.1f m from it" % _player.global_position.distance_to(begins))
	await _side_by_side("at the start")
	var old := Game.flags.keys().filter(func(f: Variant) -> bool: return (String(f).begins_with("l2_") or String(f) in GONE) and Game.flag(StringName(f)) and not start.flags.get(String(f)))
	_good(old.is_empty(), "nothing is known of what was done there: %s" % [old])
	var zones := _level.find_children("*", "EncounterZone", true, false)
	_good(zones.size() > 5 and zones.all(func(z: EncounterZone) -> bool: return not z.done), "all %d fights are still to come" % zones.size())
	_good(_level.find_child("Foreman0", true, false) != null, "the foreman is there")
	var before: Dictionary = was.level_states.l2_workings.items
	var used: Dictionary = _level.save_state().items
	# Whatever was taken has gone from the tree: each of those is back
	var missing := before.keys().filter(func(k: String) -> bool: return _level.get_node_or_null(NodePath(k)) == null)
	_good(missing.is_empty(), "all %d things that were used or taken are there, but %s" % [before.size(), missing])
	var same := before.keys().filter(func(k: String) -> bool: return k != FIRST and before[k] is bool and before[k] and used.get(k) is bool and used[k])
	_good(same.is_empty(), "and none is used: %s" % [same])
	for key: String in before:
		if before[key] is Dictionary and before[key].has("solved"):
			var now: Variant = used.get(key)
			_good(not (now is Dictionary and now.get("solved", false)), "%s is unsolved" % key)
	if host:
		_good(await _until(func() -> bool: return SaveFile.read().level == String(STORY), 10.0), "the save stands in the Workings")
		var now := SaveFile.read()
		_good(String(LATER) in now.reached and now.reached.size() == was.reached.size(), "and all chapters stay open: %s" % [now.reached])
		_good(now.completed.size() == was.completed.size(), "what was found the first time still counts")
	_leave_copy("restarted")
	await _meet("restarted")
	return true

func act_later(_port: int) -> bool:
	if host and not (await _click("Chapters") and await _click("The Cisterns") and await _click("Restart chapter")):
		return false
	if not await _arrive(LATER):
		return false
	var start: Dictionary = was.level_starts.l3_cisterns
	_carries(start.loadout, start.other, "in the Cisterns")
	_leave_copy("later")
	await _meet("later")
	return true
