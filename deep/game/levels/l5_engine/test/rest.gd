extends SceneTree
# Whoever is stranded below the crown gives up, goes home and hears again when there is a way. Every line should end in "right".

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l5_engine/test/rest_stage.gd").new()
	root.add_child(stage)
	await stage.play()
	quit(1 if stage.wrong else 0)
