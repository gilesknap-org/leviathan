extends SceneTree
# Run on the approved rigs before sculpting. Never derive gameplay sizes from a costume.
# tools/run.sh headless --script res://tests/creature_reference.gd -- <folder>
# Write reference measurements and a trace of the actual hitboxes through a stride and a strike.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var script: GDScript = load("res://tests/creature_reference_stage.gd")
	if not script.can_instantiate():
		quit(1)
		return
	var stage: Node = script.new()
	root.add_child(stage)
	await stage.run()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
