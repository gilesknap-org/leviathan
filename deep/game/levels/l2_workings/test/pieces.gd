extends SceneTree
# Uses each of this level's own pieces and says whether it did what it should: run.sh headless --fixed-fps 60 --script res://levels/l2_workings/test/pieces.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l2_workings/test/pieces_stage.gd").new()
	root.add_child(stage)
	quit(await stage.play())
