extends SceneTree
# Pictures of the course, for whoever dresses it:
#   run.sh render --script res://levels/induction/tests/views.gd -- <folder> [only=way2,end,certificate]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# Loaded late, as it speaks to the autoloads.
	await load("res://levels/induction/tests/view_list.gd").new().run(self, OS.get_cmdline_user_args())
	quit()
