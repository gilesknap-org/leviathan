extends SceneTree
# A bot plays Topside from the beach to the blowhole. run.sh headless --fixed-fps 60 --script res://levels/topside/test/playthrough.gd --
#   side=1   also the things nobody has to do: the Nellie, the kite, the ring    the rest as for l1_station's

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/topside/test/walk_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	# Stuck, not finished, or dead once too often
	quit(1 if stage.get(&"fell_short") == true else 0)
