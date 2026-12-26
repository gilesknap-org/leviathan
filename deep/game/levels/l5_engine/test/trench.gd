extends SceneTree
# run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/trench.gd : out of the trench between the ring's outer shelf and the chamber's wall,
# from the whole length of it, in 16 directions, by keys alone. part=0 or part=1: only every second place, to run two at once.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/trench_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
