class_name SaveFile
# One JSON save slot with a version, written atomically with a backup.

const VERSION := 1
static var path := "user://save.json"

const DEFAULTS := {
	version = VERSION, difficulty = 1, level = "", step = 0, away = {}, checkpoint = "", flags = {}, loadout = {},
	level_states = {}, level_starts = {}, reached = [], completed = {}, stats = {}, journal = [], seconds = 0.0,
}

static func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

static func write(data: Dictionary) -> bool:
	data["version"] = VERSION
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		push_warning("Cannot write save: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open(path.get_base_dir())
	if FileAccess.file_exists(path):
		dir.rename(path, path + ".bak")
	return dir.rename(path + ".tmp", path) == OK

## Always returns a complete dictionary; empty `level` means nothing usable was found.
static func read() -> Dictionary:
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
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
	# Future versions migrate here, oldest first.
	return out

static func erase() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
