extends SceneTree
# One player comes out under the sky, and it is saved there: then they die, then they quit and continue, and each time they stand
# there again with nothing to run from, and get the end. Every line should end in "right".
# run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/shore.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/shore_stage.gd").new()
	root.add_child(stage)
	await stage.play()
	quit(0 if stage.wrong == 0 else 1)
