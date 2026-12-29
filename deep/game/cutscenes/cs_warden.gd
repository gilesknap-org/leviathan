extends "res://cutscenes/own_eyes.gd"
# They have every right. Four of them come out of the dark and nobody dares to breathe; the smallest one there walks up
# to the largest; the note is answered; and it is their courtesy, not their strength, that is hard to look at.
# The level walks them in, strikes the fork 2.4 s into ward_02 and has them bow from 1.7 s after that (l4_fever.gd, _meet).

const FORK := "res://models/gear/pickup_fork.glb"
const HERE := Vector3(0, 9.55, 74)
const PLACES := {A = Vector3(-2.2, 9.55, 70.6), B = Vector3(2.9, 9.55, 71.0), C = Vector3(-4.6, 9.55, 67.6), D = Vector3(4.8, 9.55, 67.2)}
## When each begins to bow, after the fork.
const BOWS := {A = 1.7, B = 2.9, D = 3.4, C = 3.9}
## How fast the cub's clips carry it, m/s.
const GAIT := {&"walk": 0.43, &"run": 2.07}

var _kin := {}
var _cub: BiscuitModel
var _real: Node3D
var _marlow: CoopExtra
## How far the hand with the fork is up.
var _up := 0.0

func _direct() -> void:
	pauses = {&"ward_01": 3.6, &"ward_02": 0.5, &"ward_03": 6.8, &"ward_04": 1.2, &"ward_05": 2.3}
	tail = 4.0
	for id_: String in PLACES:
		_kin[id_] = Game.level.find_child("Kin" + id_, true, false)
		# They lay asleep until now, and the guest is only told to let them go: it would see them spring up
		if _kin[id_]:
			_kin[id_].model.stand()
			if not _kin[id_].model.held():		# whoever comes in the middle finds them in their bow
				_kin[id_].model.player.play(&"idle", 0.0)
	var tully := actor(TULLY, floor_at(HERE.x + 1.2, HERE.z - 0.15, HERE.y), 8.0)
	var cast := both(floor_at(HERE.x, HERE.z, HERE.y), 0.0, floor_at(HERE.x + 2.2, HERE.z + 0.35, HERE.y), 6.0)
	_marlow = cast[0]
	for one: CoopExtra in cast:
		if one:
			one.lit(false)
			one.look(PLACES.B + Vector3(0, 1.9, 0))
	var fork := prop(FORK, Vector3.ZERO)
	_marlow.suit.shaped.connect(_hand.bind(fork))
	_real = get_tree().get_first_node_in_group(&"biscuit")
	if _real:
		_real.hide()
	_cub = BiscuitModel.new()
	add_child(_cub)
	_cub.position = floor_at(HERE.x - 0.35, HERE.z - 0.9, HERE.y)
	_cub.feel("curious")
	var glow := lamp(Vector3(-2.0, 10.45, 73.0), Color("bfe6ff"), 0.6, 4.0)	# their light, on small faces
	var struck := on(&"ward_02", 2.4)
	# Out of the dark, to you.
	shot(0.0, HERE + Vector3(-1.0, 2.05, 3.1), Vector3(0.3, 10.5, 69), {to = HERE + Vector3(-0.85, 1.95, 2.4), look_to = Vector3(0.3, 10.6, 69), fov = 58.0})
	# Not moving.
	shot(on(&"ward_01", -0.7), Vector3(0.45, 10.35, 69.9), Vector3(0.45, 10.62, 74.0), {to = Vector3(0.4, 10.4, 70.5), fov = 38.0, ease = 1.0})
	act(on(&"ward_01", -0.7), _marlow.look.bind(PLACES.A + Vector3(0, 1.7, 0)))
	# The fork, held up between Marlow and the nearest.
	var note := {to = HERE + Vector3(1.0, 1.63, 0.3), look_to = Vector3(-1.9, 10.85, 70.9), fov = 46.0, fov_to = 42.0, focus = 1.0}
	shot(struck - 1.15, HERE + Vector3(1.05, 1.66, 0.42), Vector3(-1.7, 10.9, 70.9), note)
	act(struck - 1.0, _lift.bind(1.0, 0.75))
	act(struck + 0.45, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(v: float) -> void: note.focus = v, 1.0, 4.4, 0.8))
	# The smallest and the largest.
	act(struck - 0.3, _trot.bind([Vector2(-1.25, 72.07)], 1.9, &"walk"))
	shot(struck + 1.7, Vector3(-4.1, 10.05, 73.6), Vector3(-1.5, 10.35, 71.7), {to = Vector3(-3.6, 9.98, 73.2), look_to = Vector3(-1.4, 10.05, 71.8), fov = 46.0, fov_to = 38.0})
	act(struck + 3.4, _feel.bind(&"stroke", "happy"))
	for id_: String in BOWS:
		act(struck + BOWS[id_] + 2.1, _pace.bind(id_, 0.04))
	# All of them, before two who have come with a drill.
	shot(on(&"ward_03", -1.6), HERE + Vector3(0.75, 1.95, 3.2), Vector3(-0.6, 10.2, 70.5), {to = HERE + Vector3(0.45, 2.0, 2.7), fov = 56.0, ease = 1.0})
	act(on(&"ward_03", -1.4), _lift.bind(0.0, 1.4))
	# How many.
	shot(on(&"ward_03", -0.1), Vector3(0.95, 11.05, 71.85), HERE + Vector3(-0.05, 1.68, 0.0), {to = Vector3(0.75, 11.05, 72.15), fov = 36.0, ease = 1.0})
	act(on(&"ward_03", -0.1), func() -> void:
		glow.position = Vector3(-0.6, 11.3, 72.0)
		_marlow.look(PLACES.A + Vector3(0, 0.7, 0)))
	# Tully would tell.
	shot(on(&"ward_04", -0.6), Vector3(-0.35, 10.7, 71.0), HERE + Vector3(0.58, 1.32, -0.1), {to = Vector3(-0.2, 10.75, 71.35), fov = 44.0, ease = 1.0})
	act(on(&"ward_04", -0.6), func() -> void:
		tully.rotation_degrees.y = 58.0
		_marlow.look(PLACES.A + Vector3(0, 0.4, 0)))
	act(on(&"ward_04", 0.7), _marlow.look.bind(tully.position + Vector3.UP * 1.1))
	act(on(&"ward_05", 0.1), _marlow.look.bind(HERE + Vector3(-0.3, 0.6, -1.6)))
	act(on(&"ward_05", -0.4), tully.settle_into.bind(&"sad", 1.2))
	# They let you through.
	var stands := Transform3D(Basis.IDENTITY, HERE)
	into_eyes(after(&"ward_05", 0.9), stands * Vector3(-1.25, PlayerMotor.EYE + 0.05, 0.36), Vector3(-0.6, 10.2, 70.0), stands, {fov = 54.0, ease = -1.6})
	var wait := 0.2
	for id_: String in BOWS:
		act(after(&"ward_05", wait), _pace.bind(id_, 1.0))
		wait += 0.35
	# It goes first, between them, and is out of sight behind the far one when the picture is yours again.
	act(after(&"ward_05", 0.6), _trot.bind([Vector2(0.3, 70.4), Vector2(-0.2, 67.2), Vector2(-6.3, 64.6)], 3.2, &"run"))

func _lift(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_up", to, seconds)

## The fork stands in the fist, held up beside the helmet for all to see.
func _hand(fork: Node3D) -> void:
	var suit := _marlow.suit
	var to := Vector3(0.38, 1.5, -0.52)
	var wrist := to
	for i in 2:
		suit.reach(&"arm", 1, wrist, Vector3(0.6, -1.0, 0.2), _up)
		suit.hold(1, Basis.IDENTITY, _up)
		wrist = to - (suit.at("prop_r").origin - suit.limb("hand", 1))
	# Closed round it also while it hangs down
	if _up < 1.0:
		suit.hold(1, suit.at("hand_r").basis.orthonormalized() * suit.grip[1].inverse())
	fork.global_transform = suit.bones.global_transform * suit.at("prop_r").orthonormalized() * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.1, 0))

func _pace(which: String, rate: float) -> void:
	var w: Warden = _kin[which]
	if is_instance_valid(w) and w.model.player:
		w.model.player.speed_scale = rate

func _feel(clip: StringName, mood: String) -> void:
	_cub.play(clip)
	_cub.feel(mood)

func _trot(points: Array, seconds: float, clip: StringName) -> void:
	var way := Curve3D.new()
	way.add_point(_cub.position)
	for p: Vector2 in points:
		way.add_point(floor_at(p.x, p.y, HERE.y))
	var length := way.get_baked_length()
	_cub.play(clip, length / seconds / float(GAIT[clip]))
	var t := create_tween()
	t.tween_method(func(far: float) -> void:
		_cub.position = way.sample_baked(far)
		var on_to := way.sample_baked(minf(far + 0.4, length)) - _cub.position
		if on_to.length() > 0.1:
			_cub.rotation.y = lerp_angle(_cub.rotation.y, atan2(-on_to.x, -on_to.z), 1.0 - exp(-10.0 * get_process_delta_time())), 0.0, length, seconds)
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
