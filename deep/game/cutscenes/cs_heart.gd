extends "res://cutscenes/own_eyes.gd"
# The thump has been heard since the first level. This is what makes it, and it is forty metres tall.
# She beats three times, nine seconds apart: as one looks up; on "Something is feeding on her"; and with the player back at the rail.

const Grip := preload("res://levels/l5_engine/engine_grip.gd")

const BEAT := 0.9
const DECK := 24.12
## Where the rail has gone, Tully; at the end of what is left of it, whoever has just come in; the other one at the other end.
const MARK := Vector3(-1.1, DECK, 42.0)
const GAP := Vector3(-0.36, DECK, 42.0)
const OTHER := Vector3(1.95, DECK, 41.84)
const RAIL_Y := 25.17
const WOUND := Vector3(10.74, 18.2, 6.2)
const HEAD := Vector3(26.6, 31.0, 15.4)
const NEST := Vector3(15.24, 2.6, 8.8)

var _walker: CoopExtra
var _pal: CoopExtra
var _tully: Actor
## Tully's lens, to be looked at.
var _eye := Node3D.new()
var _pat := 0.0

func _init() -> void:
	pauses = {&"heart_01": 4.6, &"heart_02": 2.1, &"heart_03": 2.1}
	tail = 4.0

func _direct() -> void:
	var fx := WorldFx.current
	if fx and fx.beating:
		fx.since = maxf(fx.interval - BEAT, 0.0)
	_tully = actor(TULLY, floor_at(GAP.x, GAP.z, DECK), 0.0)
	_tully.dim(0.7)
	_tully.add_child(_eye)
	_eye.position = Vector3(0, 1.0, -0.15)
	var people := both(floor_at(-0.8, 45.35, DECK), 0.0, floor_at(OTHER.x, OTHER.z, DECK), -4.0, &"lookout")
	_walker = people[0]
	_walker.lit(false)
	_walker.hide()
	_walker.suit.clips.playback_default_blend_time = 0.4
	_walker.suit.shaped.connect(_hands.bind(_walker))
	_pal = people[1]
	if _pal:
		_pal.lit(false)
		_pal.look(Vector3(0.0, 22.0, 0.0))
		_pal.suit.shaped.connect(_hands.bind(_pal))

	# Out of the passage; and she beats, with everything she has, or nobody would know what they are looking at.
	var eye := marlow().view.camera.global_position
	out_of_eyes(eye + Vector3(0, 0.12, -1.3), Vector3(0.0, 21.5, 0.0), {fov_to = 66.0})
	act(BEAT, _shine)

	# Up to the rail.
	var up := 1.8
	act(up, func() -> void:
		_walker.show()
		_walker.rest = &"lookout"
		_walker.look(Vector3(0.0, 26.0, 0.0))
		var way := PackedVector3Array()
		# The rock comes up through the deck at the end, a hand's breadth in one step: up it goes half a step early, or the
		# foot in front is in it.
		for i in 28:
			var at := Vector3(-0.8, DECK, 45.35).lerp(MARK, (i + 1) / 28.0)
			var here := floor_at(at.x, at.z, DECK)
			way.append(Vector3(at.x, maxf(here.y, floor_at(at.x, maxf(at.z - 0.11, MARK.z), DECK).y), at.z))
		_walker.walk(way))
	for i in 4:
		sound(up + 0.25 + i * 0.5, &"step_metal", Vector3(-0.7, DECK, 44.6 - i * 0.78), -8.0)
	sound(up + 2.15, &"step_metal", MARK, -5.0)
	shot(up, Vector3(0.75, 26.05, 47.6), Vector3(0.2, 23.0, 0.0), {to = Vector3(0.45, 26.45, 45.9), look_to = Vector3(0.6, 21.5, 0.0), fov = 52.0})
	# There it is.
	var face := on(&"heart_01", -0.4)
	light(face, after(&"heart_01", 0.3), Vector3(-0.5, 27.0, 38.4), Color("ffbf94"), 3.4, 7.0).light_volumetric_fog_energy = 0.0
	light(face, after(&"heart_01", 0.3), Vector3(-2.9, 26.6, 44.4), Color("8fe0cc"), 1.6, 4.5).light_volumetric_fog_energy = 0.0
	shot(face, Vector3(0.75, 25.25, 38.95), Vector3(-0.72, 25.62, 42.0), {to = Vector3(0.4, 25.35, 39.2), fov = 42.0, focus = 3.3})
	# Two very small people, on a ledge.
	var tiny := after(&"heart_01", 0.3)
	light(tiny, on(&"heart_02", -0.45), Vector3(-0.3, 28.0, 38.2), Color("ffc49a"), 46.0, 12.0).light_volumetric_fog_energy = 0.0
	act(tiny, _face_tully.bind(toward(GAP, HEAD) + 8.0))
	shot(tiny, Vector3(-19.2, 24.4, -0.5), Vector3(-1.6, 25.2, 42.0), {to = Vector3(-19.3, 24.2, -3.0), look_to = Vector3(-0.9, 25.0, 42.0), fov = 12.5, fov_to = 14.5})
	# Tully shows the drill,
	var shows := on(&"heart_02", -0.45)
	act(shows - 0.1, _tully.play.bind(&"point"))
	act(shows + 0.25, func() -> void: _walker.look(HEAD))
	light(shows, on(&"heart_02", 0.75), Vector3(1.3, 26.8, 39.6), Color("ffc49a"), 2.0, 5.0).light_volumetric_fog_energy = 0.0
	shot(shows, Vector3(1.65, 25.1, 39.55), Vector3(-0.6, 25.5, 42.0), {to = Vector3(1.45, 25.1, 39.75), fov = 45.0, focus = 3.0})
	# the way it went,
	shot(on(&"heart_02", 0.75), Vector3(3.0, 27.5, 31.0), Vector3(27.0, 30.5, 15.6), {to = Vector3(3.8, 22.0, 27.5), look_to = WOUND, fov = 46.0, fov_to = 40.0, ease = -1.6})
	# and what came in with it. It moves in its sleep.
	var nest := on(&"heart_02", 2.15)
	act(nest - 0.2, _feed)
	light(nest, on(&"heart_03", -0.7), NEST + Vector3(3.6, 3.4, 5.2), Color("ff9a5c"), 3.0, 9.0).light_volumetric_fog_energy = 0.2
	shot(nest, Vector3(18.5, 1.0, 17.0), NEST + Vector3(0, 0.6, 0), {to = Vector3(18.1, 1.15, 15.6), look_to = NEST, fov = 48.0, fov_to = 45.0})
	sound(nest + 0.3, &"brood_idle", NEST, 4.0)
	# There is only the one to start with.
	var two := on(&"heart_03", -0.7)
	act(two - 0.1, _face_tully.bind(50.0))
	act(two - 0.1, _tully.settle_into.bind(&"idle", 0.0))
	act(two + 0.1, func() -> void:
		_walker.look(_eye)
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_pat", 1.0, 0.75))
	sound(two + 0.85, &"step_metal", GAP + Vector3.UP, -16.0)
	act(after(&"heart_03", 0.1), func() -> void: _walker.look(WOUND))
	light(two, after(&"heart_03", 0.5), Vector3(0.3, 26.9, 39.6), Color("ffbf9c"), 2.4, 5.5).light_volumetric_fog_energy = 0.0
	light(two, after(&"heart_03", 0.5), Vector3(-2.7, 26.6, 44.0), Color("8fe0cc"), 1.4, 4.5).light_volumetric_fog_energy = 0.0
	shot(two, Vector3(0.8, 25.05, 39.15), Vector3(-0.72, 25.58, 42.0), {to = Vector3(0.55, 25.15, 39.4), fov = 42.0, focus = 3.2})
	# From the way there, up to her.
	var eyes := after(&"heart_03", 0.5)
	var after_ := Transform3D(Basis.IDENTITY, floor_at(MARK.x, MARK.z + 0.06, DECK) + Vector3.UP * 0.02)
	into_eyes(eyes, after_.origin + Vector3(0.35, 2.0, -0.95), WOUND, after_, {fov = 54.0, ease = -1.6})

func _face_tully(yaw: float) -> void:
	_tully.rotation_degrees.y = yaw

## Moss has a hand on the rail. The rock has come up so high where Marlow stands that the rail is out of reach there: that arm
## hangs, whatever the clip does with it. And for a moment the right hand is on Tully's head.
func _hands(who: CoopExtra) -> void:
	if who == _walker:
		var there := smoothstep(0.4, 0.08, absf(who.position.z - MARK.z))
		who.suit.reach(&"arm", 0, Vector3(-0.36, 1.04, -0.08), Vector3(-0.3, 0, 1), there)
		if there > 0.01:
			who.suit._face(who.suit._bone("hand", 0), Basis(Vector3(0.98, -0.15, -0.11), Vector3(-0.19, -0.92, -0.35), Vector3(-0.05, 0.36, -0.93)), there)
	else:
		Grip.close(who.suit, 0, Vector3(1.72, RAIL_Y + 0.03, 41.6), Vector3(1, 0.1, 0.15), Vector3(0, -0.6, -0.8), Vector3(-1, -0.3, 0.6), 1.0, 0.85)
	if who == _walker and _pat > 0.0 and _tully.skeleton:
		var id := _tully.skeleton.find_bone("head")
		var top := (_tully.skeleton.global_transform * _tully.skeleton.get_bone_global_pose(id)).origin
		var lift := sin(_pat * PI) * 0.12
		Grip.close(who.suit, 1, top + Vector3(-0.02, 0.21 + lift, 0.0), Vector3(-0.3, 0.1, -1), Vector3(0.1, -1, 0), Vector3(0.7, -0.6, 0.5), _pat, 0.1)

func _feed() -> void:
	var brood: Brood = Game.level.get("brood")
	if is_instance_valid(brood):
		brood.model.process_mode = Node.PROCESS_MODE_PAUSABLE
		brood.model._start(&"birth", 0.7)
		# At her full size her head would hang out between the ribs of the case
		brood.model.scale = Vector3.ONE * 0.74

func _settle() -> void:
	var brood: Brood = Game.level.get("brood")
	if is_instance_valid(brood):
		brood.model.process_mode = Node.PROCESS_MODE_INHERIT
		brood.model.scale = Vector3.ONE

func _shine() -> void:
	for heart: EngineHeart in Game.level.find_children("*", "EngineHeart", true, false):
		create_tween().tween_method(heart.stir, 0.0, 3.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for at: Vector3 in [Vector3(-17, 25, 20), Vector3(5, 36, 22), Vector3(-6, 12, 22)]:
		var glow := lamp(at, Color("ff9a70"), 0.0, 25.0)
		glow.light_volumetric_fog_energy = 0.0
		var t := create_tween()
		t.tween_property(glow, "light_energy", 30.0, 0.4).set_trans(Tween.TRANS_SINE)
		t.tween_property(glow, "light_energy", 0.0, 5.6).set_trans(Tween.TRANS_SINE)
