extends SceneTree
# From the wreck to the exit by one of the three ways, with keys and mouse and nothing else.
# run.sh headless --fixed-fps 60 --script res://levels/l3_cisterns/test/hands.gd -- way=choir|stair|threads calm=1 seed=1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l3_cisterns/test/hands_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
