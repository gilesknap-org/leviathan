extends SceneTree
# Play one cutscene in its level and save frames spread over it, to look at the staging:
#   run.sh cut id=cs_eye level=l3_cisterns out=/abs/dir/eye [frames=8]
# Time runs as fast as it can. at=1,5,9 picks the moments instead; skip=3 holds
# the skip button from then on. call=_power starts it through a method of the level, place=x,y,z,yaw
# puts the player there first, flags=a,b sets flags. Prints each shot, line and hand back with its time, and warns when
# the camera is inside or behind something solid or an enemy is in the picture.
# film=1 draws every frame, for --write-movie; film=5 saves five pictures a second instead. before=lift.go(2) has the level do that first. probe=1 goes through every frame for jumps, slides and things in each other
# (cut_probe.gd). cost=1 saves nothing and says what a picture costs the graphics card in each shot, on High (tier=2) at the full
# size: SIZE=3840x2160 run.sh render --fixed-fps 10 --disable-vsync --script res://tests/cut.gd -- id=.. level=.. cost=1. real=1 comes in as the game does and measures every
# picture in real time instead, without --fixed-fps: the heaviest second, and each picture over 33 ms. moss=1 stands Moss in as the other player, moss=0 looks from Moss's side.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var stage: Node = load("res://tests/cut_stage.gd").new()
	root.add_child(stage)
	await stage.film(OS.get_cmdline_user_args())
	stage.queue_free()
	await load("res://tests/tidy.gd").up(self)
	quit()
