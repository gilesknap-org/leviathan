extends SceneTree
# Tests and pictures of the quiet puzzles.
#   run.sh headless --fixed-fps 60 --script res://puzzles/test/run.gd -- boiler,post_1 [solve,pad,focus,slow,mouse,hints,fuzz,save,tully]
#   run.sh render --script res://puzzles/test/run.gd -- boiler shots out=/dir views=...
# Several ids and several checks may be given with commas; no checks means all of them.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var bench := load("res://puzzles/test/bench.gd") as GDScript
	if not bench or not bench.can_instantiate():
		print("FAIL the bench itself does not compile")
		quit(1)
		return
	var node: Node = bench.new()
	root.add_child(node)
	var bad: int = await node.run(OS.get_cmdline_user_args())
	node.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit(1 if bad else 0)
