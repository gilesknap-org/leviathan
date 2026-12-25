extends Node
# Every mesh that was built for the kit and the levels can be drawn (world/build/outline.gd).

const Outline := preload("res://world/build/outline.gd")

func run() -> Array[String]:
	var bad: Array[String] = []
	var seen := [0, 0]
	_look("res://world", bad, seen)
	_look("res://levels", bad, seen)
	if seen[0] < 400 or seen[1] < 8:
		bad.append("hardly anything was looked at: %d meshes, %d scenes" % seen)
	return bad

func _look(folder: String, bad: Array[String], seen: Array) -> void:
	for file in DirAccess.get_files_at(folder):
		var path := folder.path_join(file)
		if file.ends_with(".res"):
			var mesh := load(path) as Mesh
			if mesh:
				seen[0] += 1
				if Outline.fault(mesh):
					bad.append("%s %s" % [path, Outline.fault(mesh)])
		elif file in ["geo.scn", "rock.scn"]:
			var top := (load(path) as PackedScene).instantiate()
			seen[1] += 1
			for one in Outline.faults(top):
				bad.append("%s: %s" % [path, one])
			top.free()
	for sub in DirAccess.get_directories_at(folder):
		_look(folder.path_join(sub), bad, seen)
