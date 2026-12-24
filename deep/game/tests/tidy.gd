extends RefCounted
# Leave nothing behind before quitting, so that any leak Godot reports is a real one.

static func up(tree: SceneTree) -> void:
	if tree.current_scene:
		tree.current_scene.queue_free()
	for id: String in ["Sfx", "Music", "Fx", "Story"]:
		for p: Node in tree.root.get_node(id).find_children("*", "", true, false):
			if p is AudioStreamPlayer or p is AudioStreamPlayer3D:
				p.stop()
	# The mixer lets go of a stopped sound in its own time.
	await tree.create_timer(0.3, true, false, true).timeout
