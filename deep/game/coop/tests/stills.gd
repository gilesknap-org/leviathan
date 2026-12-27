extends SceneTree
# Pictures of a level as it is laid out for two.
#   run.sh render --script res://coop/tests/stills.gd -- level=l2_workings out=/tmp/two flags=l2_store_quiet views=-60,2,40>-68,2,36
# views= camera>target, several with ";". <name>|camera>target counts from the first node of that name or class.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	await load("res://coop/tests/stills_stage.gd").new().run(self)
	await load("res://tests/tidy.gd").up(self)
	quit()
