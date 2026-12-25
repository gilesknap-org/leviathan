extends SceneTree
# Small promises, kept or not: run.sh headless --fixed-fps 60 --script res://levels/topside/test/rules.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = (load("res://levels/topside/test/rules_stage.gd") as GDScript).new()
	root.add_child(stage)
	await stage.play()
	quit()
