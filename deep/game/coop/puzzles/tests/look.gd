extends SceneTree
# Pictures of a pair playing the test level, through a player's eyes or from outside.
#   run.sh render --fixed-fps 60 --script res://coop/puzzles/tests/look.gd -- out=/tmp/look at=1:6:a,1:6:x,6:9:b
# at= room : seconds into the play : a or b for eyes, x for a view from beside them

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	await load("res://coop/puzzles/tests/look_stage.gd").new().run(self)
	await load("res://tests/tidy.gd").up(self)
	quit()
