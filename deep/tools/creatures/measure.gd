extends SceneTree
# Save the game's actual measurements BEFORE changing a skin. Bone names survive reimport.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0]
	var base := "res://models/creatures/" + id
	var model := (load(base + ".glb") as PackedScene).instantiate()
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	# Resolve this after startup. Enemy code needs the game's autoloads.
	var sizes: Script = load("res://enemies/body_map.gd")
	var boxes: Script = load("res://enemies/rig_hitboxes.gd")
	var keep: int = boxes.find_bone(sk, [info.get("head_bone", "head")]) if "head" in info.get("weak_bones", []) else -1
	print("Measure ", id, " preserving ", sk.get_bone_name(keep) if keep >= 0 else "no extra bones")
	var parts := {}
	for p in sizes._measure(sk, [], keep):
		var b := p.box
		parts[sk.get_bone_name(p.bone)] = [sk.get_bone_name(p.parent) if p.parent >= 0 else "",
			b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z]
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_string(JSON.stringify(parts, "\t", false, true) + "\n")
	file.close()
	model.free()
	await load("res://tests/tidy.gd").up(self)
	quit()
