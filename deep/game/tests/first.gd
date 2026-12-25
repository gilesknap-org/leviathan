extends SceneTree
# The first ten minutes as a new player meets them, on film:
#   run.sh render --fixed-fps 60 --disable-vsync --script res://tests/first.gd -- out=<folder> pad=1 part=arrive
# part: arrive (title to the spanner), bite (first skitter), gun (the workshop, a death, a retry)
# every=1.0 seconds between frames; blows and shots are kept frame by frame (bursts=2 of each)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/first_stage.gd").new()
	root.add_child(stage)
	await stage.film(OS.get_cmdline_user_args())
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
