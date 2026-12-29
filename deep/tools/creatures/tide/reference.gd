extends SceneTree
# Run on the original imports. Store the exact bone-space boxes that gameplay used.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var maps: Script = load("res://enemies/body_map.gd")
	var targets: Script = load("res://enemies/rig_hitboxes.gd")
	var args := OS.get_cmdline_user_args()
	var table := {}
	var current := args.size() > 1 and args[1] == "check"
	for id in ["host", "skitter"]:
		var scene := (load("res://models/creatures/%s.glb" % id) as PackedScene).instantiate()
		var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var head: int = targets.find_bone(sk, ["head"]) if id == "host" else -1
		var parts: Array = maps.parts(id, sk, [""], head) if current else maps._measure(sk, [""], head)
		table[id] = []
		for p in parts:
			var a: Vector3 = p.box.position
			var b: Vector3 = p.box.size
			table[id].append([sk.get_bone_name(p.bone), a.x, a.y, a.z, b.x, b.y, b.z])
		print(id, " reference boxes ", parts.size())
		scene.free()
	var text := JSON.stringify(table, "", false, true) + "\n"
	if current:
		if text != FileAccess.get_file_as_string(args[0]):
			push_error("Rest boxes differ")
			quit(1)
			return
		print("All bone names and boxes match")
	else:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(text)
	quit()
