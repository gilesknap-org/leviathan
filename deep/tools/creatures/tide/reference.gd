extends SceneTree
# Run on the original imports. Store the exact bone-space boxes that gameplay used.
func _init() -> void:
	var table := {}
	for id in ["host", "skitter"]:
		var scene := (load("res://models/creatures/%s.glb" % id) as PackedScene).instantiate()
		var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var head := RigHitboxes.find_bone(sk, ["head"]) if id == "host" else -1
		var parts := BodyMap._measure(sk, [""], head)
		table[id] = []
		for p in parts:
			var a: Vector3 = p.box.position
			var b: Vector3 = p.box.size
			table[id].append([sk.get_bone_name(p.bone), a.x, a.y, a.z, b.x, b.y, b.z])
		print(id, " reference boxes ", parts.size())
		scene.free()
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(table, "", false, true) + "\n")
	quit()
