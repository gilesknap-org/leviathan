extends SceneTree
# mend.gd -- <level>: see mender.gd, which needs the game's autoloads and so is loaded once they are there.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var node: Node = load("res://world/build/mender.gd").new()
	root.add_child(node)
	await node.run(OS.get_cmdline_user_args()[0])
	quit()
