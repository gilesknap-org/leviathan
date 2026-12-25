extends Node
# The lists in core/needs.json of what is read ahead behind the loading screen are as the levels are now. Each level is gone into in a game of
# its own, for what one has read is there for the next. Sounds and pictures are not minded: some come by chance, and they are read in no time.

const AT_ONCE := 3
const MINDED: Array[String] = ["glb", "tscn", "scn", "res"]

func run() -> Array[String]:
	var bad: Array[String] = []
	var out := ProjectSettings.globalize_path("user://needs_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(out)
	var left: Array[String] = []
	for level: Dictionary in Game.LEVELS + [Game.COURSE]:
		if Game.has_level(level.id) and String(level.id) not in left:
			left.append(String(level.id))
	var levels := left.duplicate()
	var running: Array[int] = []
	while left or running:
		while left and running.size() < AT_ONCE:
			running.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--script", "res://tests/loading.gd", "--", "levels=" + left.pop_back(), "write=" + out]))
		await get_tree().create_timer(0.2).timeout
		running = running.filter(func(pid: int) -> bool: return OS.is_process_running(pid))
	for id: String in levels:
		var file := "%s/%s.json" % [out, id]
		var now: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
		if now is not Array:
			bad.append("%s could not be gone into" % id)
			continue
		DirAccess.remove_absolute(file)
		var had := Transit.needs_of(id)
		var new: Array = now.filter(func(f: String) -> bool: return f not in had and f.get_extension() in MINDED)
		if new:
			bad.append("%s also asks for %d files that are not read ahead, such as %s: run tools/needs.sh %s" % [id, new.size(), new[0], id])
	DirAccess.remove_absolute(out)
	return bad
