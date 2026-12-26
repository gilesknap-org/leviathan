extends "res://cutscenes/own_eyes.gd"
# The thump has been heard since the first level. This is what makes it, and it is forty metres tall.
# Dark until she beats; then again on "Something is feeding on her", and a third time with the player back at the rail.

const BEAT := 1.8
const RAIL := Vector3(0.0, 24.12, 42.7)

func _init() -> void:
	pauses = {&"heart_01": 3.4, &"heart_02": 3.0, &"heart_03": 2.6}
	tail = 3.7

func _direct() -> void:
	var fx := WorldFx.current
	if fx and fx.beating:
		fx.since = maxf(fx.interval - BEAT, 0.0)
	var wound := Vector3(10.74, 18.2, 6.2)
	var tully := actor(TULLY, Vector3(0.75, 24.12, 42.3), 0.0)
	tully.dim(0.7)

	var pal := other(Vector3(-1.6, 24.12, 42.3), -4.0)
	if pal:
		pal.lit(false)
		pal.look(Vector3(0.0, 22.0, 0.0))
	# Out to where the rail has gone.
	out_of_eyes(Vector3(0.1, 25.75, 40.7), Vector3(0.0, 20.5, 0.0), {fov_to = 70.0})
	# One beat with everything she has, or nobody would know what they are looking at.
	act(BEAT, _shine)
	# From beside her: somebody very small, on a ledge.
	var tiny := after(&"heart_01", 0.2)
	light(tiny, on(&"heart_02", -0.6), Vector3(-0.8, 25.7, 40.4), Color("ffc890"), 30.0, 5.0).light_volumetric_fog_energy = 0.0
	act(tiny, func() -> void: tully.position.x = 0.2)
	shot(tiny, Vector3(-17.4, 24.4, -0.5), Vector3(-2.2, 25.4, 42.0), {to = Vector3(-17.5, 24.2, -3.5), look_to = Vector3(-1.2, 25.2, 42.0), fov = 19.0, fov_to = 22.0})
	# Down the drill, the way it went.
	shot(on(&"heart_02", -0.6), Vector3(3.0, 27.5, 31.0), Vector3(27.0, 30.5, 15.6), {to = Vector3(3.8, 22.0, 27.5), look_to = wound, fov = 46.0, fov_to = 40.0, ease = -1.6})
	# And what came in with it. She beats, and lights it.
	shot(on(&"heart_02", 1.75), Vector3(7.5, 6.6, 32.0), Vector3(12.8, 5.0, 7.5), {to = Vector3(9.8, 5.0, 28.0), look_to = Vector3(14.4, 3.4, 8.4), fov = 42.0, fov_to = 36.0})
	sound(on(&"heart_02", 3.0), &"brood_idle", Vector3(15.2, 2.0, 8.8), 4.0)
	# There is only the one to start with.
	shot(on(&"heart_03", -0.9), Vector3(0.95, 25.1, 40.6), Vector3(0.25, 25.12, 42.3), {to = Vector3(0.85, 25.1, 40.8), fov = 34.0, focus = 2.0})
	light(on(&"heart_03", -0.9), after(&"heart_03", 0.45), Vector3(1.6, 26.4, 40.6), Color("ff9a78"), 0.9, 3.5)
	act(on(&"heart_03", -0.6), tully.play.bind(&"idle_look"))
	var eyes := after(&"heart_03", 0.45)
	act(eyes, tully.hide)
	into_eyes(eyes, Vector3(0.05, 26.2, 41.2), Vector3(0.0, 21.5, 0.0), Transform3D(Basis.IDENTITY, RAIL), {fov = 68.0})

func _shine() -> void:
	for heart: EngineHeart in Game.level.find_children("*", "EngineHeart", true, false):
		create_tween().tween_method(heart.stir, 0.0, 3.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for at: Vector3 in [Vector3(-17, 25, 20), Vector3(5, 36, 22), Vector3(-6, 12, 22)]:
		var glow := lamp(at, Color("ff9a70"), 0.0, 25.0)
		glow.light_volumetric_fog_energy = 0.0
		var t := create_tween()
		t.tween_property(glow, "light_energy", 30.0, 0.4).set_trans(Tween.TRANS_SINE)
		t.tween_property(glow, "light_energy", 0.0, 5.6).set_trans(Tween.TRANS_SINE)
