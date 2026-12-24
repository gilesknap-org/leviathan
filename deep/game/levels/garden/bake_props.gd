extends SceneTree
# Turns props.py's output into props/*.res: run.sh headless --script res://levels/garden/bake_props.gd

func _init() -> void:
	var dir := ProjectSettings.globalize_path("res://").path_join("../tools/world/.tools/build/garden")
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/props.json"))
	var raw := RawMesh.new(dir + "/props.bin")
	DirAccess.make_dir_absolute("res://levels/garden/props")
	for id: String in table:
		var swap := {}
		var m := raw.mesh(table[id], true, swap)
		var err := ResourceSaver.save(m, "res://levels/garden/props/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
		print(id, " ", m.get_aabb(), " ", err)
	quit()
