extends SceneTree
# Writes every material in WorldMaterials to res://world/materials/<name>.tres.

func _init() -> void:
	var Library: GDScript = load("res://world/materials/library.gd")
	var names: Array = Library.names()
	for file in DirAccess.get_files_at("res://world/textures/signs"):
		if file.ends_with(".webp") and not names.has(file.get_basename()):
			names.append(file.get_basename())
	for id: String in names:
		var m: Material = Library.make(id)
		if not m:
			push_error("No recipe for " + id)
			continue
		m.resource_name = id
		ResourceSaver.save(m, Library.DIR + id + ".tres")
	print("materials: %d" % names.size())
	quit()
