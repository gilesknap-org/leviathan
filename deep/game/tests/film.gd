extends SceneTree
# Play a scene and save frames, to look at motion and fights:
#   run.sh render --script res://tests/film.gd -- out=/tmp/f at=1,2,3 spawn=skitter*3,host bot=competent
# scene=res://tests/arena.tscn  place=x,y,z  face=yaw,pitch (degrees)  kit=all  weapon=breacher
# do=0.5:fire,1.2:reload,2:!fire   press (or with ! release) actions at times
# open=pause_menu, bench, reader... opens a screen   save=mid or save=after pretends there is a save
# pad=1 shows the controller's buttons and gives its aim assist
# flags=l2_fuse_east,l2_fuse_sump   what has happened already; do=1:+l2_fuse_timber happens then, do=1:fight/FightYard2 starts that fight   size=1.7 the size of what is read in play
# have=0/6   injectors and flares, with kit=all
# stop=x with enter=<level> leaves out the level's opening scene and its name
# wait=0 stops enemies being told where the player is   calm=1 makes the player invulnerable

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/film_stage.gd").new()
	root.add_child(stage)
	await stage.film(OS.get_cmdline_user_args())
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
