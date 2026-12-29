extends SceneTree
# SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/people_survey.gd -- <out> [kettle|workings|later]
func _init() -> void:
	take.call_deferred()

func take() -> void:
	await process_frame
	var stage := Node.new()
	stage.set_script(load("res://tests/people_survey_stage.gd"))
	root.add_child(stage)
	await stage.run()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
