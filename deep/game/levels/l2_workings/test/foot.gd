extends SceneTree
# The whole level on foot: nobody moves the player, nothing is used but by the key, nothing is granted. Stops where it cannot go on.
# run.sh headless --fixed-fps 60 --script res://levels/l2_workings/test/foot.gd -- seed=1 [mortal=1]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l2_workings/test/foot_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
