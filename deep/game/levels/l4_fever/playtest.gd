extends SceneTree
# Plays parts of the level with a scripted player: run.sh headless --script res://levels/l4_fever/playtest.gd -- <test>...

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage: Node = load("res://levels/l4_fever/playtest_stage.gd").new()
	root.add_child(stage)
	await stage.run(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
