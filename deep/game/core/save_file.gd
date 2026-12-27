class_name SaveFile
# One JSON save slot with a version, written atomically with a backup.

const VERSION := 1
static var path := "user://save.json"
## What the last read() found: &"none", &"good", &"backup" when only the older copy could be
## read, &"lost" when there is a save but none of it can be.
static var condition := &"none"

const DEFAULTS := {
	version = VERSION, difficulty = 1, level = "", step = 0, chapter = "", turn = 0, checkpoint = "", flags = {}, loadout = {},
	level_states = {}, level_starts = {}, reached = [], completed = {}, stats = {}, journal = [], clues = [], measured = {}, openings = {}, seconds = 0.0,
	waiting = false, behind = {},
}

static func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

static func write(data: Dictionary) -> bool:
	data["version"] = VERSION
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		push_warning("Cannot write save: %s" % error_string(FileAccess.get_open_error()))
		return false
	var text := JSON.stringify(data, "\t")
	file.store_string(text)
	file.close()
	# A full disk only shows in what is missing afterwards.
	if FileAccess.get_file_as_string(path + ".tmp") != text:
		push_warning("The save was not written whole")
		return false
	var dir := DirAccess.open(path.get_base_dir())
	if FileAccess.file_exists(path):
		dir.rename(path, path + ".bak")
	return dir.rename(path + ".tmp", path) == OK

## Always returns a complete dictionary; empty `level` means nothing usable was found.
static func read() -> Dictionary:
	condition = &"lost" if exists() else &"none"
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
			condition = &"good" if candidate == path else &"backup"
			return upgrade(json.data)
	return DEFAULTS.duplicate(true)

static func upgrade(data: Dictionary) -> Dictionary:
	var out := DEFAULTS.duplicate(true)
	for key: String in out:
		if not data.has(key):
			continue
		var numeric: bool = out[key] is int or out[key] is float
		if typeof(data[key]) == typeof(out[key]) or (numeric and (data[key] is float or data[key] is int)):
			out[key] = data[key]
	# Saves made up the food hoist, when that had a kind of visit of its own: the story stands at its foot
	if data.get("away") is Dictionary and data.away:
		out.level = str(data.away.level)
		out.checkpoint = str(data.away.checkpoint)
	if not data.has("behind"):
		_came_through(out)
	# Future versions migrate here, oldest first.
	return out

## Saves from before one could look round cleared levels do not say which they came through: those before their place in the story.
static func _came_through(data: Dictionary) -> void:
	for at: Dictionary in [data] + data.level_starts.values():
		var step := int(at.get("step", 0))
		if at.get("chapter", ""):
			step = Game.place_of(at.chapter, int(at.turn))
		at["behind"] = {}
		for id: String in data.completed:
			if Game.place_of(id, 0) in range(step):
				data.completed[id]["mark"] = 0
				at.behind[id] = 0

static func erase() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
