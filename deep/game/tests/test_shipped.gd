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
	# The artist's own models, which the finished game goes without
	var models: Array[String] = []
	for path in files:
		if path.get_extension() == "glb":
			if left_out.call(path):
				models.append(path)
			continue
		if path.get_extension() in ["scn", "res"]:
			if not left_out.call(path):
				for needed in ResourceLoader.get_dependencies(path):
					if Array(needed.split("::")).any(left_out):
						bad.append("%s needs %s, which is left out of the finished game" % [path, needed])
			continue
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
	# A file named as the script loads, or a model named anywhere
	var held := RegEx.create_from_string("(?:(?:preload\\(|extends |path=)\"|\"(?=res://models/))(res://[^\"\\n]+)\"")
	# A path put together as the game runs: "res://models/%s.glb", or a folder that a name is added to
	var made := RegEx.create_from_string("\"(res://[^\"\\n]*(?:%[^\"\\n]*|/))\"")
	var blank := RegEx.create_from_string("%[0-9]*[sd]")
	for path: String in texts:
		if path.ends_with(".gd"):
			for m in made.search_all(texts[path]):
				var like := blank.sub(m.get_string(1), "*", true) + ("*" if m.get_string(1).ends_with("/") else "")
				var hit := models.filter(func(f: String) -> bool: return f.match(like))
				if hit:
					bad.append("%s may load %s by \"%s\", which is left out of the finished game" % [path, hit[0], m.get_string(1)])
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
		if file.get_extension() in ["gd", "tscn", "tres", "glb", "scn", "res"]:
			into.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		if not sub.begins_with("."):
			_list(folder.path_join(sub), into)
