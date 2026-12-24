extends SceneTree
# Loads exported creatures the way Godot does and prints facing, scale and clips.
# godot --headless --path <any project> --script check_godot.gd -- <file.glb> <head bone> ...


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size(), 2):
		check(args[i], args[i + 1])
	quit()


func check(path: String, head: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		print("FAILED ", path)
		return
	var root := doc.generate_scene(state)
	var found := root.find_children("*", "Skeleton3D", true, false)
	print(path.get_file())
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		print("  mesh ", mi.name, " aabb ", mi.get_aabb(), " materials ", mi.mesh.get_surface_count())
	if found.is_empty():
		return
	var sk := found[0] as Skeleton3D
	var xf := Transform3D.IDENTITY
	var n: Node = sk
	while n and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var h := xf * sk.get_bone_global_rest(sk.find_bone(head))
	print("  skeleton scale ", xf.basis.get_scale(), " bones ", sk.get_bone_count(), " head at ", h.origin,
		" (forward is -Z) head scale ", h.basis.get_scale())
	var ap := root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for a in ap.get_animation_list():
		print("  clip ", a, " ", snappedf(ap.get_animation(a).length, 0.001))
	root.free()
