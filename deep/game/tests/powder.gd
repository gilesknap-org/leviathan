extends SceneTree
# SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/powder.gd -- <out> [detail|last|distance|cases|shells|volley|trace|cost]
func _init() -> void:
	take.call_deferred()

func take() -> void:
	await process_frame
	var stage := Node.new()
	stage.set_script(load("res://tests/powder_stage.gd"))
	if not stage.has_method("run"):
		stage.free()
		quit(1)
		return
	root.add_child(stage)
	await stage.run()
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
