extends SceneTree
# A bot plays the level from the wreck to the exit, with keys and mouse, by the choir.
# run.sh headless --fixed-fps 60 --script res://levels/l3_cisterns/test/run.gd --
# from=0 to=99 calm=1 (cannot be hurt) skill=average|competent seed=1; steps are in run_stage.gd.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l3_cisterns/test/run_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
