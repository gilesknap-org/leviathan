extends SceneTree
# SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/creature_film.gd -- <folder> [id]
# Identical trajectories and lighting for both builds. Each strip samples eight frames.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var script: GDScript = load("res://tests/creature_film_stage.gd")
	if not script.can_instantiate():
		quit(1)
		return
	var stage: Node = script.new()
	root.add_child(stage)
	await stage.run()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
