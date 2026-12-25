extends SceneTree
# run.sh headless --script res://levels/l5_engine/test/ladder.gd : see ladder_stage.gd
# edge and every wall, as hands do it; no path and no help. Ends with whether the last was reached. Tries it eight times, a little to the side each time.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/ladder_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
