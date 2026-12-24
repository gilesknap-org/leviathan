extends SceneTree
# Plays the Garden with a scripted player: run.sh headless --script res://levels/garden/playtest.gd -- walk [from=N] | falls

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage: Node = load("res://levels/garden/playtest_stage.gd").new()
	root.add_child(stage)
	await stage.run(OS.get_cmdline_user_args())
	quit()
