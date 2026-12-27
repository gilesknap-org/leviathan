extends SceneTree
# Swims at every raft from eight sides at three states of the tide.
# run.sh headless --fixed-fps 60 --script res://levels/l3_cisterns/test/rafts.gd -- [only=RaftStair,RaftA] [ways=jump,push,fall,under] [all=1] [bare=1]
# With a guest: run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l3_cisterns/test/pair_rafts.gd delay=40 loss=2 most=900 rooms=RaftStair

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/l3_cisterns/test/rafts_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit(1 if stage.bad else 0)
