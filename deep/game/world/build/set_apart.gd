extends SceneTree
# set_apart.gd -- kit [files...] | <level>: draws surfaces apart that would flicker (apart.gd), in the kit's pieces or in a built level's geo.scn.
# build.sh calls it after the kit's builders and after a level; run it again until it changes nothing; FOR_TWO=1 lays the level out for two players.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var node: Node = load("res://world/build/set_apart_node.gd").new()
	root.add_child(node)
	await node.run(OS.get_cmdline_user_args())
	quit()
