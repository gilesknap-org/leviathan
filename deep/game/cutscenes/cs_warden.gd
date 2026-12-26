extends Staging
# They have every right. Four of them come out of the dark and nobody dares to breathe; the smallest one there walks up
# to the largest; the note is answered; and it is their courtesy, not their strength, that is hard to look at.
# The level walks them in, strikes the fork 2.4 s into ward_02 and has them bow from 1.7 s after that (l4_fever.gd, _meet).

const ARMS := "res://models/gear/fp_arms.glb"
const FORK := "res://models/gear/pickup_fork.glb"
const HERE := Vector3(0, 9.55, 74)
const PLACES := {A = Vector3(-2.2, 9.55, 70.6), B = Vector3(2.9, 9.55, 71.0), C = Vector3(-4.6, 9.55, 67.6), D = Vector3(4.8, 9.55, 67.2)}
## When each begins to bow, after the fork.
const BOWS := {A = 1.7, B = 2.9, D = 3.4, C = 3.9}

var _kin := {}
var _cub: BiscuitModel
var _real: Node3D
var _arms: Node3D

func _direct() -> void:
	pauses = {&"ward_01": 3.6, &"ward_02": 0.5, &"ward_03": 6.8, &"ward_04": 1.2, &"ward_05": 2.3}
	tail = 4.0
	for id_: String in PLACES:
		_kin[id_] = Game.level.find_child("Kin" + id_, true, false)
	var tully := actor(TULLY, HERE + Vector3(0.95, 0, -0.1), 8.0)
	var pal := other(HERE + Vector3(2.05, 0, 0.4), 6.0)
	if pal:
		pal.lit(false)
		pal.look(PLACES.B + Vector3(0, 1.9, 0))
	_real = get_tree().get_first_node_in_group(&"biscuit")
	if _real:
		_real.hide()
	_cub = BiscuitModel.new()
	add_child(_cub)
	_cub.position = HERE + Vector3(-0.35, 0, -0.9)
	_cub.feel("curious")
	var glow := lamp(Vector3(-2.0, 10.45, 73.0), Color("bfe6ff"), 0.6, 4.0)	# their light, on small faces
	var struck := on(&"ward_02", 2.4)
	# Out of the dark, to you.
	shot(0.0, HERE + Vector3(0, 1.75, 2.6), Vector3(0, 10.5, 69), {to = HERE + Vector3(0, 1.75, 1.7), look_to = Vector3(0, 10.7, 69), fov = 63.0})
	# Not moving.
	shot(on(&"ward_01", -0.7), Vector3(-1.0, 10.2, 69.5), Vector3(0.75, 10.35, 73.9), {to = Vector3(-0.75, 10.22, 70.0), fov = 36.0})
	# The fork.
	var eye := HERE + Vector3(0, 1.78, 0)
	var facing := Vector3(-2.0, 11.0, 71.0)
	var note := {fov = 50.0, focus = 0.7}
	shot(struck - 1.1, eye, facing, note)
	act(struck - 1.1, _raise.bind(eye, facing))
	act(struck + 0.7, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(v: float) -> void: note.focus = v, 0.7, 4.0, 0.8))
	# The smallest and the largest.
	act(struck - 0.3, _trot.bind(Vector3(-1.25, 9.55, 72.07), 1.9, &"walk"))
	act(struck + 1.7, func() -> void: _arms.hide())
	shot(struck + 1.7, Vector3(-4.1, 10.05, 73.6), Vector3(-1.5, 10.35, 71.7), {to = Vector3(-3.6, 9.98, 73.2), look_to = Vector3(-1.4, 10.05, 71.8), fov = 46.0, fov_to = 38.0})
	act(struck + 3.4, _feel.bind(&"stroke", "happy"))
	for id_: String in BOWS:
		act(struck + BOWS[id_] + 2.1, _pace.bind(id_, 0.04))
	# All of them.
	shot(on(&"ward_03", -1.5), eye + Vector3(-0.1, 0, 0.5), Vector3(-2.3, 10.0, 71.0), {to = eye + Vector3(0.1, 0, 0.4), look_to = Vector3(2.7, 10.0, 71.2), fov = 52.0, ease = -1.5})
	# He would tell you.
	shot(on(&"ward_04", -0.6), HERE + Vector3(-0.35, 1.75, 0.45), HERE + Vector3(0.93, 0.98, -0.1), {to = HERE + Vector3(-0.25, 1.72, 0.4), fov = 38.0, focus = 1.6})
	act(on(&"ward_04", -0.6), func() -> void:
		glow.hide()
		tully.rotation_degrees.y = 110.0)
	act(on(&"ward_05", -0.9), tully.settle_into.bind(&"sad", 1.2))
	# They let you through.
	shot(after(&"ward_05", 0.7), eye, Vector3(0, 9.9, 70.6), {to = HERE + Vector3(0, 1.85, 0), look_to = Vector3(0, 11.4, 62), fov = 63.0, ease = -1.6})
	var wait := 0.2
	for id_: String in BOWS:
		act(after(&"ward_05", wait), _pace.bind(id_, 1.0))
		wait += 0.35
	act(after(&"ward_05", 0.9), _trot.bind(Vector3(-6.4, 9.55, 65.3), 2.3, &"run"))
	player_after = Transform3D(Basis.IDENTITY, HERE)

func _raise(eye: Vector3, look: Vector3) -> void:
	var arms := prop(ARMS, eye)
	_arms = arms
	arms.transform = Transform3D(Basis.IDENTITY, eye).looking_at(look).translated_local(Vector3(0.1, 0.06, -0.1))
	var player: AnimationPlayer = arms.find_children("*", "AnimationPlayer", true, false)[0]
	player.play(&"use", 0.0, 0.42)
	get_tree().create_timer(0.7, false).timeout.connect(player.pause)
	# Held upright between finger and thumb
	var fork := prop(FORK, Vector3(-0.008, -0.075, -0.56), 0.0, arms)
	fork.rotation_degrees = Vector3(82, 0, 0)

func _pace(which: String, rate: float) -> void:
	var w: Warden = _kin[which]
	if is_instance_valid(w) and w.model.player:
		w.model.player.speed_scale = rate

func _feel(clip: StringName, mood: String) -> void:
	_cub.play(clip)
	_cub.feel(mood)

func _trot(to: Vector3, seconds: float, clip: StringName) -> void:
	var way := to - _cub.position
	_cub.rotation.y = atan2(-way.x, -way.z)
	_cub.play(clip, 1.3)
	var t := create_tween()
	t.tween_property(_cub, "position", to, seconds)
	t.tween_callback(_feel.bind(&"idle_curious", "curious"))

## Skipped early they are still on their way; and a bow, once held, is never let go of by the level.
func _settle() -> void:
	if is_instance_valid(_real):
		_real.show()
	for id_: String in _kin:
		var w: Warden = _kin[id_]
		if not is_instance_valid(w):
			continue
		_pace(id_, 1.0)
		w.model.release()
		w.global_position = PLACES[id_]
		var way: Vector3 = HERE - PLACES[id_]
		w.rotation.y = atan2(-way.x, -way.z)
		w.reset_physics_interpolation()
