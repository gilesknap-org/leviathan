extends SceneTree
# The Nellie from outside, on her course, with everybody aboard and the weather round her:
#   run.sh render --fixed-fps 30 --disable-vsync --script res://cutscenes/landing/test/out_look.gd -- out=<dir> at=2 view=<name>[,<name>] [tier=2] [bench=1]
#   at=t:view,t:view       each moment with its own view (see VIEWS in out_stage.gd), or a shot of LandingOutside by its letter
#   from=x,y,z to=x,y,z    a view of one's own, in the space that goes level with the boat; fov=40

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://cutscenes/landing/test/out_stage.gd").new()
	root.add_child(stage)
	await stage.film()
	quit()
