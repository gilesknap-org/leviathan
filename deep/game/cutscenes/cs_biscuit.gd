extends "res://cutscenes/own_eyes.gd"
# A theft, played straight, and then the other thing: an animal that takes food from a hand and lets itself be stroked.
# Biscuit lies where the mast lay. Marlow is down on one knee before it, Tully stands behind it with a wrench in the left
# claw, and the camera keeps to one side of that line (OUT). What touches is tied together: the wrench hangs from the claw,
# then from the jaws; the hard tack from the glove, then from the jaws; the glove on the head goes with the head.

const DEN := Vector3(-27.6, 0, 8.9)
## From Biscuit to Marlow; and to the side the camera stands on.
const HERE := Vector3(-0.574, 0, -0.819)
const OUT := Vector3(-0.819, 0, 0.574)
## Biscuit's yaw when it faces Marlow, and when it shows the camera what it has got.
const TO_MARLOW := 35.0
const TO_US := 112.0
const KNEE := 1.0
const TULLY_YAW := 60.0
## The left claw of Tully standing idle, and how far along the wrench its middle is.
const CLAW := Vector3(-0.41, 0.235, -0.26)
const HANDLE := 0.14
## From Biscuit's middle to its teeth as it snatches, and when in the clip they close: on the way up again, at the height of the claw.
const JAWS := 0.315
const SNATCH := 1.12
## Metres a second its walk and run are made for, over the ground.
const WALK := 0.43
const RUN := 1.9
## Where it waits on the path at the end, where the wrench lies then, and where Marlow stands, with room for Moss on the left.
const PATH: Array[Vector3] = [Vector3(-28.2, 0, 10.3), Vector3(-27.75, 0, 10.85), Vector3(-26.9, 0, 11.3), Vector3(-26.45, 0, 11.5)]
const LEFT := Transform3D(Basis(Vector3.UP, 0.7), Vector3(-26.82, 0, 11.2))
const STAND := Vector3(-29.75, 0, 9.85)
## On top of the first finger and under the thumb, in the frame of the bone `prop_r`: -x along the fingers, y towards the
## thumb, z out of the palm.
const PINCH := Transform3D(Basis.IDENTITY, Vector3(-0.074, 0.066, 0.008))
## Between the teeth, x forwards, y up, z to its right: the wrench, the big end to its left; the hard tack on top of it.
const CARRIED := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.04))
const BITTEN := Transform3D(Basis.IDENTITY, Vector3(0.055, 0.011, 0.0))
const FINGERS: Array[String] = ["thumb1_r", "thumb2_r", "index1_r", "index2_r", "fingers1_r", "fingers2_r"]
## The middle of its brow from the bone `head`: x right, y forwards, z up.
const BROW := Vector3(0.0, 0.075, 0.112)

var _biscuit: Biscuit
var _bones: Skeleton3D
var _ears := Ears.new()
var _marlow: CoopExtra
var _tully: Actor
var _tool: Node3D
## The fingers of a hand that holds nothing.
var _open := {}
var _tack: Node3D
var _den := Vector3.ZERO
var _heading := 0.0
var _way: Tween
## How far Marlow bends over; how much of the right arm the scene has; and what for: 0 the biscuit, 1 the head.
var _bend := 0.0
var _arm := 0.0
var _stroking := false
## How near the hard tack is to the teeth, and how far back along the head the glove has gone.
var _near := 0.0
var _along := 0.0
## The wrench swung round in its teeth, out of the way of a hand.
var _askew := 0.0

## The frills, laid back under a hand.
class Ears extends SkeletonModifier3D:
	var back := 0.0
	func _process_modification() -> void:
		var bones := get_skeleton()
		if back < 0.01:
			return
		var across := bones.get_bone_global_pose(bones.find_bone("head")).basis.x.normalized()
		for part: String in ["frill1a_r", "frill1a_l", "frill2a_r", "frill2a_l"]:
			var i := bones.find_bone(part)
			var pose := bones.get_bone_global_pose(i)
			pose.basis = Basis(across, back * (0.85 if "1" in part else 0.5)) * pose.basis
			bones.set_bone_global_pose(i, pose)

func _direct() -> void:
	pauses = {&"bis_01": 3.5, &"bis_02": 4.5, &"bis_03": 1.3, &"bis_04": 2.3, &"bis_05": 2.6, &"bis_06": 3.7, &"bis_07": 2.9}
	tail = 5.0
	_biscuit = Game.level.get(&"biscuit")
	_bones = _biscuit.model.find_children("*", "Skeleton3D", true, false)[0]
	_bones.add_child(_ears)
	_den = _ground(DEN)
	# It has no will of its own until this is over.
	_biscuit.set_physics_process(false)
	_biscuit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_biscuit.global_position = _den
	_face_to(TO_MARLOW)
	var knee := _ground(DEN + HERE * KNEE)
	var stand := _ground(DEN - HERE * 1.36 + OUT * 0.1)
	var two := both(knee, TO_MARLOW + 180.0, _ground(DEN - HERE * 0.5 - OUT * 1.3), toward(DEN - HERE * 0.5 - OUT * 1.3, DEN) , &"crouch")
	_marlow = two[0]
	var pal := two[1]
	_marlow.rest = &"crouch"
	for part in FINGERS:
		_open[part] = _marlow.suit.bones.get_bone_pose_rotation(_marlow.suit.bones.find_bone(part))
	_marlow.suit.clips.playback_default_blend_time = 0.5
	_marlow.suit.clips.play(&"crouch", 0.0)
	_marlow.look(_biscuit._mouth)
	_marlow.suit.shaped.connect(_reach_out)
	_marlow.hide()
	if pal:
		pal.lit(false)
		pal.look(_biscuit._mouth)
		pal.hide()
	_tully = actor(TULLY, stand, TULLY_YAW)
	_tully.hide()
	_give_wrench()
	var glow := lamp(_den + OUT * 2.6 - HERE * 0.6 + Vector3.UP * 2.3, Color("ffd9a8"), 0.5, 6.5)

	# Out it comes.
	out_of_eyes(_den + HERE * 1.15 + OUT * 0.42 + Vector3.UP * 0.42, _den + Vector3.UP * 0.21, {fov_to = 33.0, ease = -1.7})
	act(0.0, _biscuit.act.bind(&"uncurl", "calm"))
	act(2.0, _pose.bind(&"idle_curious", "curious"))
	# Down to where it can see who has lifted that mast.
	var meet := 2.75
	act(meet, func() -> void:
		_marlow.show()
		_tully.show())
	shot(meet, _den - HERE * 1.2 + OUT * 0.95 + Vector3.UP * 0.86, _den + HERE * 0.6 + Vector3.UP * 0.72, {to = _den - HERE * 0.98 + OUT * 0.92 + Vector3.UP * 0.8, fov = 54.0, fov_to = 51.0})
	# The theft. One of them has understood how this is done.
	var theft := after(&"bis_01", 0.55)
	var middle := _den - HERE * 0.2
	if pal:
		act(theft, pal.show)
	shot(theft, middle + OUT * 3.75 + Vector3.UP * 0.7, middle + Vector3.UP * 0.8, {to = middle + OUT * 3.55 + Vector3.UP * 0.68, fov = 45.0, ease = 1.0})
	var goal := _tully.transform * (CLAW + Vector3(HANDLE, 0, 0))
	var line := (goal - _den) * Vector3(1, 0, 1)
	var close := goal - line.normalized() * JAWS
	# Round, away from that helmet, and up the slope as if by chance.
	var stroll := [_den, _den + HERE * 0.03 + OUT * 0.2, _den.lerp(close, 0.5) + OUT * 0.14, close]
	var walks := _line(stroll).get_baked_length() / 0.72
	act(theft + 0.15, _go.bind(stroll, 0.72, toward(_den, goal), &"steal"))
	var bite := theft + 0.15 + walks + SNATCH
	act(bite - SNATCH, _say.bind(&"biscuit_steal"))
	act(bite - SNATCH, _biscuit.model.feel.bind("happy"))
	act(bite, func() -> void:
		_into_the_jaws(_tool, CARRIED, 0.1)
		_tully.play(&"startled", 0.22))
	sound(bite, &"spanner_hit_metal", goal, -12.0)
	# Down there, where it happens.
	shot(bite - 1.45, goal + OUT * 1.12 + HERE * 0.42 + Vector3.UP * 0.2, goal + HERE * 0.13 + Vector3.UP * 0.02, {to = goal + OUT * 0.98 + HERE * 0.34 + Vector3.UP * 0.16, fov = 38.0, focus = 1.05})
	shot(bite + 0.85, middle + OUT * 3.5 + Vector3.UP * 0.68, middle + Vector3.UP * 0.8, {to = middle + OUT * 3.2 + Vector3.UP * 0.62, look_to = middle + Vector3.UP * 0.76, fov = 45.0, ease = 1.0})
	# Back with it to the middle, and down to work.
	act(on(&"bis_02", 0.35), _go.bind([close, close.lerp(_den, 0.3) + OUT * 0.26, _den + OUT * 0.06 + HERE * 0.03], 0.8, TO_US, &"sit_down"))
	act(on(&"bis_03", -0.3), _marlow.look.bind(stand + Vector3.UP * 0.95))
	act(on(&"bis_03", 0.9), _marlow.look.bind(_biscuit._mouth))
	# "It is eating my left wrench."
	var eats := on(&"bis_04", -1.35)
	act(eats - 0.5, _chew.bind(true))
	shot(eats, _den + HERE * 0.3 + OUT * 1.5 + Vector3.UP * 0.25, _den - HERE * 0.75 + Vector3.UP * 0.7, {to = _den + HERE * 0.28 + OUT * 1.36 + Vector3.UP * 0.24, look_to = _den - HERE * 0.75 + Vector3.UP * 0.73, fov = 50.0})
	# Marlow's side of it: what was in a pocket.
	var offer := on(&"bis_05", -1.45)
	act(offer, func() -> void:
		_chew(false)
		_face_to(TO_MARLOW)
		_pose(&"idle", "curious")
		_take_tack()
		_askew = -0.35
		_marlow.play(&"revive"))
	act(offer + 0.1, _ease.bind("_bend", 0.22, 1.2))
	act(offer + 0.15, _ease.bind("_arm", 1.0, 1.25))
	shot(offer, _den + HERE * 0.55 + OUT * 2.45 + Vector3.UP * 0.66, _den + HERE * 0.56 + Vector3.UP * 0.73, {to = _den + HERE * 0.5 + OUT * 2.1 + Vector3.UP * 0.58, look_to = _den + HERE * 0.54 + Vector3.UP * 0.6, fov = 43.0})
	# Nose, whiskers, teeth: it is let to come, and takes it.
	var takes := after(&"bis_05", 0.55)
	shot(on(&"bis_05", 1.55), _den + HERE * 0.62 + OUT * 0.72 + Vector3.UP * 0.44, _den + HERE * 0.38 + Vector3.UP * 0.33, {to = _den + HERE * 0.56 + OUT * 0.6 + Vector3.UP * 0.4, fov = 38.0, focus = 0.75})
	act(takes - 0.95, _pose.bind(&"idle_curious", "curious"))
	act(takes - 0.9, _say.bind(&"biscuit_sniff"))
	act(takes - 0.75, _ease.bind("_near", 1.0, 0.75))
	act(takes, func() -> void:
		_into_the_jaws(_tack, BITTEN, 0.16)
		_biscuit.model.feel("happy"))
	sound(takes, &"domino", _den + HERE * 0.32 + Vector3.UP * 0.3, -14.0)
	act(takes + 0.22, _ease.bind("_near", -0.4, 0.8))
	act(takes + 0.55, _pose.bind(&"happy", "happy"))
	act(takes + 0.6, _say.bind(&"biscuit_happy"))
	act(takes + 0.8, _ease.bind("_arm", 0.0, 1.1))
	act(takes + 0.8, _ease.bind("_bend", 0.0, 1.1))
	# The first frame again. It is worse.
	var worse := on(&"bis_06", -1.5)
	shot(worse, middle + OUT * 3.2 + Vector3.UP * 0.62, middle + Vector3.UP * 0.76, {to = middle + OUT * 2.95 + Vector3.UP * 0.6, fov = 45.0, ease = 1.0})
	act(worse, func() -> void:
		_face_to(TO_US)
		_pose(&"sit", "happy")
		_chew(true)
		_marlow.play(&"crouch"))
	act(on(&"bis_06", 0.2), _marlow.look.bind(stand + Vector3.UP * 0.95))
	# A hand on its head.
	var hand := on(&"bis_07", -1.8)
	act(hand, func() -> void:
		_chew(false)
		_tack.hide()
		_askew = 0.0
		_tool.position.z = -0.07
		_face_to(TO_MARLOW)
		_pose(&"stroke", "happy")
		_stroking = true
		_marlow.look(_biscuit._mouth)
		_marlow.play(&"revive"))
	act(hand + 0.05, _ease.bind("_bend", 0.26, 1.0))
	act(hand + 0.1, _ease.bind("_arm", 1.0, 1.05))
	act(hand + 0.75, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_property(_ears, "back", 1.0, 0.5))
	act(hand + 1.2, _say.bind(&"biscuit_stroke"))
	for i in 4:
		act(hand + 1.25 + i * 1.2, _ease.bind("_along", 1.0, 0.65))
		act(hand + 1.9 + i * 1.2, _ease.bind("_along", 0.0, 0.5))
	shot(hand, _den + HERE * 0.5 + OUT * 2.3 + Vector3.UP * 0.62, _den + HERE * 0.54 + Vector3.UP * 0.74, {to = _den + HERE * 0.46 + OUT * 2.0 + Vector3.UP * 0.56, look_to = _den + HERE * 0.52 + Vector3.UP * 0.6, fov = 43.0})
	shot(after(&"bis_07", -0.2), _den + HERE * 0.42 + OUT * 1.0 + Vector3.UP * 0.62, _den + HERE * 0.27 + Vector3.UP * 0.42, {to = _den + HERE * 0.36 + OUT * 0.86 + Vector3.UP * 0.58, fov = 38.0, focus = 0.95})
	# And off it goes, in front, as if it knew the way.
	var away := after(&"bis_07", 1.9)
	var behind := Basis(Vector3.UP, deg_to_rad(-118.0))
	var eyes := _ground(STAND) + Vector3.UP * PlayerMotor.EYE
	into_eyes(away, eyes + behind.z * 0.5 + Vector3.DOWN * 0.6, _ground(PATH[2]) + Vector3.UP * 0.3, Transform3D(behind, _ground(STAND)), {fov = 50.0, ease = -2.0})
	act(away, func() -> void:
		_tully.hide()
		_marlow.hide()
		glow.hide()
		_ears.back = 0.0
		if pal:
			pal.hide()
		_go(PATH, 2.3, toward(PATH[3], STAND), &"happy"))
	for i in 5:
		sound(away + 0.1 + i * 0.24, &"biscuit_footstep", _biscuit, -2.0)
	act(away + 1.95, _say.bind(&"biscuit_call"))
	act(away + 2.35, _lose_wrench)

# ---- hands and jaws ----------------------------------------------------

## The wrench across the front of the left claw, held by the end of its handle.
func _give_wrench() -> void:
	_tool = _biscuit._wrench()
	var bones := _tully.skeleton
	_tully.player.advance(0.0)
	var hand := BoneAttachment3D.new()
	bones.add_child(hand)
	hand.bone_name = "hand_l"
	hand.add_child(_tool)
	var held := Transform3D(Basis(Vector3.UP, -PI * 0.5), CLAW + Vector3(HANDLE, 0, 0))
	_tool.transform = (bones.global_transform * bones.get_bone_global_pose(bones.find_bone("hand_l"))).affine_inverse() * _tully.global_transform * held

func _take_tack() -> void:
	_tack = Biscuit.hard_tack()
	var glove := BoneAttachment3D.new()
	_marlow.suit.bones.add_child(glove)
	glove.bone_name = "prop_r"
	glove.add_child(_tack)
	_tack.transform = PINCH

## Out of whatever holds it, and across its teeth, without leaving the place it is in.
func _into_the_jaws(what: Node3D, lies: Transform3D, seconds: float) -> void:
	what.reparent(_biscuit._mouth)
	what.create_tween().set_trans(Tween.TRANS_SINE).tween_property(what, "transform", lies, seconds)

func _lose_wrench() -> void:
	_tool.reparent(self)
	var down := LEFT
	down.origin = _ground(LEFT.origin) + Vector3.UP * 0.02
	var t := _tool.create_tween()
	t.tween_property(_tool, "global_transform", down, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(Sfx.play.bind(&"spanner_hit_metal", down.origin, -8.0))

## Marlow's right arm, after the clip has had its say.
func _reach_out() -> void:
	var suit := _marlow.suit
	if _bend > 0.001:
		suit.turn("spine", Basis(Vector3.RIGHT, -_bend))
		suit.turn("neck", Basis(Vector3.RIGHT, _bend * 0.4))
	if _arm < 0.01:
		return
	# The other hand holds the knee from outside, clear of what Biscuit has in its mouth.
	suit.reach(&"arm", 0, suit.limb("shin", 0) + Vector3(-0.14, 0.09, 0.07), Vector3(-0.75, -0.2, 0.6), smoothstep(0.0, 0.7, _arm))
	var set_ := suit.bones.global_transform.affine_inverse()
	var to_us := set_.basis * HERE
	var wrist := suit.at("hand_r")
	var grip: Transform3D
	if _stroking:
		# Palm on the brow, fingers towards the frills, and all of it goes where the head goes.
		var head := _bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone("head"))
		var up := (head.basis.z.normalized() + Vector3.UP).normalized()
		var on_it := head * (BROW + Vector3(0, 0.045 - 0.06 * _along, 0)) + up * (0.014 + 0.10 * (1.0 - smoothstep(0.75, 1.0, _arm)))
		var back := set_.basis * up
		var from := (to_us - back * to_us.dot(back)).normalized()
		grip = Transform3D(Basis(from, from.cross(back), -back), set_ * on_it)
	else:
		# Thumb up, the hard tack flat between it and the finger, held a little short of the whiskers until it is wanted.
		var teeth: Transform3D = _biscuit._mouth.global_transform * BITTEN
		var from := (to_us + Vector3.UP * 0.5).normalized()
		var side := Vector3.UP.cross(from).normalized()
		var hand := Basis(from, from.cross(side), -side)
		var at := set_ * teeth.origin + to_us * 0.17 * (1.0 - _near) + Vector3.UP * 0.02 * (1.0 - _near)
		grip = Transform3D(hand, at) * PINCH.affine_inverse()
	for part in FINGERS:
		var bone := suit.bones.find_bone(part)
		suit.bones.set_bone_pose_rotation(bone, suit.bones.get_bone_pose_rotation(bone).slerp(_open[part], _arm))
	var prop_ := wrist.affine_inverse() * suit.at("prop_r")
	var goal := grip * prop_.affine_inverse()
	var turned := wrist.basis.orthonormalized().slerp(goal.basis.orthonormalized(), smoothstep(0.0, 0.8, _arm))
	suit.reach(&"arm", 1, goal.origin, Vector3(0.75, -0.35, 0.5), _arm)
	suit.turn("hand_r", turned * suit.at("hand_r").basis.orthonormalized().inverse())

# ---- Biscuit's part ----------------------------------------------------

func _pose(clip: StringName, mood: String) -> void:
	_biscuit.model.play(clip)
	_biscuit.model.feel(mood)

func _say(what: StringName) -> void:
	Sfx.play(what, _biscuit.global_position + Vector3.UP * 0.3)

func _chew(on_: bool) -> void:
	_biscuit.chewing = on_
	if on_:
		Sfx.play(&"spanner_hit_metal", _biscuit.global_position, -16.0)

func _process(delta: float) -> void:
	super(delta)
	# Biscuit's own wrench is moved by Biscuit; this one is Tully's. However it holds its head, the wrench stays nearly level.
	if is_instance_valid(_tool) and _tool.get_parent() == _biscuit._mouth:
		var jaws := _biscuit._mouth.global_basis.orthonormalized()
		var across := (jaws.z - Vector3.UP * jaws.z.y * 0.8).normalized()
		var above := across.cross(jaws.x).normalized()
		_tool.basis = jaws.inverse() * Basis(above.cross(across), above, across) * Basis(Vector3.UP, _askew)
		if _biscuit.chewing:
			_tool.basis *= Basis(Vector3.RIGHT, sin(_time * 15.0) * 0.1) * Basis(Vector3.BACK, sin(_time * 7.5) * 0.1)

func _face_to(yaw: float) -> void:
	if _way:
		_way.kill()
	_biscuit.rotation_degrees.y = yaw

## Along the ground at a speed its legs can keep up with; then round to `yaw`, and `then`.
func _go(points: Array, speed: float, yaw: float, then: StringName) -> void:
	if _way:
		_way.kill()
	var line := _line(points)
	_biscuit.doing = Biscuit.Do.ACT
	if speed > 1.2:
		_biscuit.model.play(&"run", speed / RUN)
	else:
		_biscuit.model.play(&"walk", speed / WALK)
	_heading = _biscuit.rotation.y
	_way = create_tween()
	_way.tween_method(func(gone: float) -> void:
		var at := line.sample_baked(gone)
		var next := line.sample_baked(gone + 0.08)
		if next.distance_to(at) > 0.02:
			_heading = rotate_toward(_heading, atan2(at.x - next.x, at.z - next.z), 5.5 * get_process_delta_time())
		_biscuit.global_position = _ground(at)
		_biscuit.rotation.y = _heading, 0.0, line.get_baked_length(), line.get_baked_length() / speed)
	if then == &"steal":
		_way.tween_callback(_biscuit.model.play.bind(then))
		return
	if speed > 1.2:
		_way.tween_callback(_biscuit.model.play.bind(&"walk", 1.6))
	_way.tween_method(func(k: float) -> void: _biscuit.rotation.y = lerp_angle(_heading, deg_to_rad(yaw), k), 0.0, 1.0, 0.45)
	_way.tween_callback(_biscuit.model.play.bind(then))
	if then == &"sit_down":
		_way.tween_interval(0.95)
		_way.tween_callback(_biscuit.model.play.bind(&"sit"))

func _line(points: Array) -> Curve3D:
	var line := Curve3D.new()
	for i in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.2
		line.add_point(points[i] * Vector3(1, 0, 1), -along * Vector3(1, 0, 1), along * Vector3(1, 0, 1))
	return line

func _ease(what: String, to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(self, what, to, seconds)

## It waits up the path. The wrench it has forgotten lies there for a while.
func _settle() -> void:
	if _way:
		_way.kill()
	_ears.queue_free()
	for thing: Node3D in [_tool, _tack]:
		if is_instance_valid(thing):
			thing.queue_free()
	_biscuit.chewing = false
	_biscuit.global_position = _ground(PATH[3]) + Vector3.UP * 0.02
	_biscuit.rotation_degrees.y = toward(PATH[3], STAND)
	_biscuit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_biscuit.set_physics_process(true)
	_biscuit.reset_physics_interpolation()
	var left := _biscuit._wrench()
	Game.level.add_child(left)
	left.global_transform = Transform3D(LEFT.basis, _ground(LEFT.origin) + Vector3.UP * 0.02)
	left.get_tree().create_timer(60.0, false).timeout.connect(left.queue_free)

func _ground(at: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 47, at.z), Vector3(at.x, 41, at.z), Layers.WORLD))
	return hit.position if hit else Vector3(at.x, 43.6, at.z)
