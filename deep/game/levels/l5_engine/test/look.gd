extends SceneTree
# Pictures of the conversation at the wound, with the bore out. run.sh render --script res://levels/l5_engine/test/look.gd -- out=<folder>

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/look_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
