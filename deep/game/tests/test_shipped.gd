extends Node
# A finished game has no test folders. What does go into it must not name a class, or a file, that is left out: such a
# script does not load, and whatever is built on it goes with it.

func run() -> Array[String]:
	var bad: Array[String] = []
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var filters: Array[String] = []
	for section in presets.get_sections():
		for one: String in str(presets.get_value(section, "exclude_filter", "")).split(",", false):
			if one.strip_edges() not in filters:
				filters.append(one.strip_edges())
	var left_out := func(path: String) -> bool: return filters.any(func(f: String) -> bool: return path.trim_prefix("res://").match(f))
	var files: Array[String] = []
	_list("res://", files)
	var texts := {}
	var gone := {}
	var naming := RegEx.create_from_string("(?m)^class_name (\\w+)")
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		if not left_out.call(path):
			texts[path] = text
		elif naming.search(text):
			gone[naming.search(text).get_string(1)] = path
	if gone.is_empty() or texts.size() < 100:
		return ["nothing was looked at: %d classes, %d scripts" % [gone.size(), texts.size()]] as Array[String]
	var quoted := RegEx.create_from_string("\"[^\"\\n]*\"")
	var remark := RegEx.create_from_string("#[^\\n]*")
	var word := RegEx.create_from_string("\\b(%s)\\b" % "|".join(gone.keys()))
	var held := RegEx.create_from_string("(?:preload\\(|extends |path=)\"(res://[^\"]+)\"")
	for path: String in texts:
		if path.ends_with(".gd"):
			var code := remark.sub(quoted.sub(texts[path], "", true), "", true)
			for m in word.search_all(code):
				bad.append("%s names %s, which is left out of the finished game with %s" % [path, m.get_string(1), gone[m.get_string(1)]])
		for m in held.search_all(texts[path]):
			if left_out.call(m.get_string(1)):
				bad.append("%s needs %s, which is left out of the finished game" % [path, m.get_string(1)])
	for level: Dictionary in Game.LEVELS + [Game.COURSE]:
		var needs := Transit.needs_of(level.id)
		if needs.is_empty():
			bad.append("%s has no list of what to read ahead: tools/needs.sh %s" % [level.id, level.id])
		for path in needs:
			if not ResourceLoader.exists(path) or left_out.call(path):
				bad.append("%s reads %s ahead, which is not there: tools/needs.sh %s" % [level.id, path, level.id])
	return bad

func _list(folder: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "tscn", "tres"]:
			into.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		if not sub.begins_with("."):
			_list(folder.path_join(sub), into)
