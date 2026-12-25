extends SceneTree
# Copies Haldie's pieces out of the Heights' geometry, so that the induction need not load a holiday village for its mascot:
#   run.sh headless --script res://levels/induction/make_haldie.gd

func _init() -> void:
	var geo: Node = (load("res://levels/heights/geo.scn") as PackedScene).instantiate()
	var root := Node3D.new()
	root.name = "Haldie"
	for part: Node in geo.find_children("part__h_*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new()
		m.name = String(part.name).trim_prefix("part__h_")
		m.mesh = part.mesh
		m.position = part.position
		root.add_child(m)
		m.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	print("haldie: ", root.get_child_count(), " pieces, saved ", error_string(ResourceSaver.save(scene, "res://levels/induction/haldie.scn", ResourceSaver.FLAG_COMPRESS)))
	root.free()
	geo.free()
	quit()
