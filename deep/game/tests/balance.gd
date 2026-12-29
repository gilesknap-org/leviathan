extends SceneTree
# Bot fights and a report:
#   run.sh balance [runs=12] [mix=skitter*3,host*2;stalker] [skill=average,competent]
#                  [difficulty=0,1,2] [kit=rivet|full] [out=report.json] [gun_seed=1000]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/balance_stage.gd").new()
	root.add_child(stage)
	await stage.report(OS.get_cmdline_user_args())
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
