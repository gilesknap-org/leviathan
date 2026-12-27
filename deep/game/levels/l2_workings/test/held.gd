extends SceneTree
# A player's own body at places where it might be held: walks, jumps, creeps and falls in from every side, then tries to get out.
# at=x,y,z;...: single places. floor=x,y,z,radius,step,part,parts: all of a floor. "void": the bodies were not there, so nothing is proved.
# middle=x,y,z before at=: only starts with open room towards there count, not those outside the walls.
# two: the level as it is for two, with the pieces only they have.
# run.sh headless --fixed-fps 60 --script res://levels/l2_workings/test/held.gd -- "at=54.5,-2,-1;17.1,-9.3,75.4"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l2_workings/test/held_stage.gd").new()
	root.add_child(stage)
	quit(mini(await stage.play(OS.get_cmdline_user_args()), 100))
