extends SceneTree
# Runs, jumps and dashes about at random from every part of a level's floor, and says where a body gets caught between floor and roof:
# walks on fixed ways never see such gaps. Ducking by itself frees it (PlayerMotor.caught); held for good is a fault.
#   run.sh headless --fixed-fps 60 --script res://tests/roam.gd -- level=l3_cisterns [seed=1] [seconds=1500] [near=x,y,z,metres]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/roam_stage.gd").new()
	root.add_child(stage)
	quit(await stage.play(OS.get_cmdline_user_args()))
