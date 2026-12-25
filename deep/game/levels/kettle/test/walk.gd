extends SceneTree
# Walks the Kettle from arrival to exit with real key events and reports. Once a visit has begun the script only turns
# the view and holds keys: it never moves the player, calls a thing's use() or sets a flag. Both visits side by side:
#   tools/run.sh headless --fixed-fps 60 --script res://levels/kettle/test/walk.gd -- visit=1 &
#   tools/run.sh headless --fixed-fps 60 --script res://levels/kettle/test/walk.gd -- visit=2 & wait
#   visit=1|2|3   after Station Nine, after the Heights, by the hoist
#   all=1         talks to everybody, eats, plays the jukebox, sits down to the games and is measured on the way
#   set=a,b       flags set before arriving, such as saved_dobbs,keep_darts
#   jumps=x,z;x,z jumps about in every direction at these places instead, looking for a way out of the room

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/kettle/test/walk_stage.gd").new()
	root.add_child(stage)
	quit(await stage.play(OS.get_cmdline_user_args()))
