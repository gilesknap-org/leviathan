extends SceneTree
# Moves the real player through parts of the level and reports.
# run.sh headless --fixed-fps 60 --script res://levels/l3_cisterns/test/walk.gd -- parts=swim,stair [empty=1] [shots=/dir/prefix]
# Part names are in walk_stage.gd. empty=1 clears the enemies: tests the way, not the fights.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l3_cisterns/test/walk_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
