extends SceneTree
# The sea, storm and island by themselves, seen from Marlow's seat, without the rest of the scene:
#   run.sh render --fixed-fps 30 --disable-vsync --script res://cutscenes/landing/test/sea_look.gd -- out=<dir> at=2,8,36.3 [view=seat|side|out|clear] [bench=1]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	# Apart from this file, which is read before the game's autoloads are there
	var stage: Node = load("res://cutscenes/landing/test/sea_stage.gd").new()
	root.add_child(stage)
	await stage.film()
	quit()
