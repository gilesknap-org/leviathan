extends "res://tests/test_foreman_hook.gd"
# Happy Haldie has no AnimationPlayer: his model poses itself. A blow big enough to make him flinch must still find a clip.

func run() -> Array[String]:
	await open_arena()
	arena.player.invulnerable = true
	# His pieces are made with the Heights; empty ones will do.
	var stage := Node3D.new()
	var geo := Node3D.new()
	geo.name = "Geo"
	stage.add_child(geo)
	for id: String in ["body", "drill", "jaw", "bow", "core", "hatch", "eye", "pupil", "lid", "arm", "glove", "leg", "boot"]:
		var piece := MeshInstance3D.new()
		piece.name = "part__h_" + id
		geo.add_child(piece)
	arena.add_child(stage)
	var h := HeightsHaldie.new()
	h.position = Vector3(0, 0.05, -14)
	stage.add_child(h)
	await ticks(3)
	var puppet := h.puppet()
	check(puppet.player == null, "he has an AnimationPlayer now: this test is out of date")
	# Awake first, or the blow starts the clip in which he notices.
	h.alert(arena.player.global_position)
	await ticks(10)
	puppet.release()
	puppet._action = &""
	# One good blow short of it.
	h._poise = h.flinch_threshold - 5.0
	h._flinch_wait = 0.0
	h.take_hit(Hit.make(40.0, &"rivet", arena.player, h.global_position + Vector3.UP * 2.0, Vector3.FORWARD))
	check(h.alive and h._flinch_wait > 0.0, "the blow did not make him flinch")
	check(puppet._clip == &"hit" and puppet._action == &"hit", "he flinched, but plays '%s'" % puppet._clip)
	await ticks(40)
	check(puppet._action != &"hit", "he never got over it")
	stage.queue_free()
	await close_arena()
	return bad
