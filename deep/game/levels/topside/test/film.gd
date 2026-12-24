extends SceneTree
# Pictures of the staged moments; film_stage.gd does it, once the autoloads are up.

func _init() -> void:
	_start.call_deferred()

func _start() -> void:
	await process_frame
	root.add_child((load("res://levels/topside/test/film_stage.gd") as GDScript).new())
