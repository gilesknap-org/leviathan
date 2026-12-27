extends SceneTree
# A bot plays the level from arrival to the Nellie by keys alone and reports. Nobody helps it: it is never put anywhere, and nothing is given, opened, pressed or struck for it.
# Ends with 0 only if it came to the end that was asked for, and with 1 if it was held up, died too often or did not finish. Takes 25 minutes of play and more: LIMIT=5400
# run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/walk.gd --
#   from=<step> to=<step>   part of the route (names as in walk_stage.gd); what came before is granted
#   calm=1                  the player cannot be hurt: tests the route, not the fights
#   honest=1                36 rivets, 6 shells, 1 injector, no arc lance (lance=1 adds it) at the start, instead of what a run from the menu gives
#   lives=25                so many deaths on one save end the walk; after the others it goes on from the save, as "Try again" does
#   pure=1                  calm=1 and honest=1
#   skill=average           or competent       seed=1

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/walk_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit(0 if stage.good else 1)
