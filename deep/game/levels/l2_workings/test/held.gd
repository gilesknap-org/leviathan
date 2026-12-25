extends SceneTree
# A player's own body at places where it might be held: walks, jumps, creeps and falls in from every side, then tries to get out.
# run.sh headless --fixed-fps 60 --script res://levels/l2_workings/test/held.gd -- "at=54.5,-2,-1;17.1,-9.3,75.4"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l2_workings/test/held_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
