extends SceneTree
# Proof of the risky parts, by number: run.sh headless --fixed-fps 60 --script res://levels/heights/test/proof.gd -- golf wheel slide

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://levels/heights/test/proof_stage.gd").new()
	root.add_child(stage)
	await stage.play(OS.get_cmdline_user_args())
	quit()
