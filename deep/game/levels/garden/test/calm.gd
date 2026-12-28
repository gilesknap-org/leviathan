extends SceneTree
# One calm walk through the Garden by hand: run.sh headless --fixed-fps 60 --script res://levels/garden/test/calm.gd -- [more=1] [skill=competent] [seed=1]
# more=1 also goes to the three secrets and drops off the near shelf once. See calm_stage.gd.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/garden/test/calm_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
