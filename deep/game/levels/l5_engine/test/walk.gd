extends SceneTree
# A bot plays the level from arrival to the Nellie and reports. run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/walk.gd --
#   from=<step> to=<step>   part of the route (names as in walk_stage.gd); what came before is granted
#   calm=1                  the player cannot be hurt: tests the route, not the fights
#   skill=average           or competent       seed=1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/walk_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
