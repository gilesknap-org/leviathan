extends SceneTree
# Compile every script in the project: run.sh headless --script res://tests/check.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var bad := 0
	var stack: Array[String] = ["res://"]
	while stack:
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			if not sub.begins_with("."):
				stack.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				var script: GDScript = load(dir.path_join(file))
				if not script or not script.can_instantiate():
					print("BAD  ", dir.path_join(file))
					bad += 1
	print("CHECKED, %d bad" % bad)
	quit(1 if bad else 0)
