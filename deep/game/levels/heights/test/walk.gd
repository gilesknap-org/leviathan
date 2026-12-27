extends SceneTree
# A bot plays the level from arrival to exit and reports. run.sh headless --fixed-fps 60 --script res://levels/heights/test/walk.gd --
#   from=0 to=99     steps of walk_stage.gd to play (the ones before `from` are granted)
#   bare=1           arrives with the spanner only
#   calm=1           the player cannot be hurt: tests the route, not the fights
#   skill=average    or competent       seed=1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/heights/test/walk_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
