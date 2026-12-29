extends SceneTree
# Launch after autoloads. See tools/foreman/README.md.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var script: GDScript = load("res://tests/foreman_stage.gd")
	if not script.can_instantiate():
		quit(1)
		return
	var stage: Node = script.new()
	root.add_child(stage)
	await stage.run()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
