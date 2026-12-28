extends SceneTree
# Comes back to the level at its late saves, as Continue does, and says what is found there. Every line should end in "right".

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/again_stage.gd").new()
	root.add_child(stage)
	await stage.play()
	quit(1 if stage.wrong else 0)
