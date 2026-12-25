extends SceneTree
# A picture of a map without playing: run.sh render --script res://tests/map_shot.gd -- level=l1_station zones=Shore,Yard out=/tmp/a.png
#   zones=all, found=SecretLost,..., at=x,y,z,yaw, goal=x,y,z, storey=2, zoom=9, size of the window by SIZE=

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/map_shot_stage.gd").new()
	root.add_child(stage)
	var opt := {}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	await stage.shoot(opt)
	quit()
