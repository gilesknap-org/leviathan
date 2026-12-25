extends SceneTree
# The lighthouse with the real puzzle in it: run.sh render --script res://levels/topside/test/lamp.gd -- out=<dir>

func _init() -> void:
	_start.call_deferred()

func _start() -> void:
	await process_frame
	root.add_child((load("res://levels/topside/test/lamp_stage.gd") as GDScript).new())
