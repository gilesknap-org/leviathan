extends "res://cutscenes/own_eyes.gd"
# The drill comes out, and she stops. In two parts, because the pull between them belongs to the player's own hands:
# the level asks for cs_bore at the wound (flag l5_pulled not set: down to "Pull it."), and again when the last poor beat has gone
# and EngineHeart.stop() has been called (l5_pulled set: the silence, the count, the spanner).
# Tully counts true: "Fifteen" falls fifteen seconds after the last beat.

const Grip := preload("res://levels/l5_engine/engine_grip.gd")

const UP := Vector3(0.72631, 0.54464, 0.41933)
const WOUND := Vector3(10.739, 18.2, 6.2)
const FIRST: Array[StringName] = [&"bore_01", &"bore_02", &"bore_03", &"bore_04"]
const SPANNER := "res://models/gear/pickup_spanner.glb"
const DECK := 17.0
## Where one stands to pull, and to hold on.
const STAND := 15.75
const NEAR := 15.32
## Where the spanner's handle is held at each end of its way: metres from its middle towards its end.
const HANDLE := 0.2

var _silence := false
var _whole: Array = []
var _held: FpModel
var _glow: OmniLight3D
var _one: CoopExtra
var _tully: Actor
## Tully's lens, to be looked at.
var _eye := Node3D.new()
var _hold := 0.0
var _gloves: HelmHands
var _close := 0.0
var _spanner: Node3D
var _asks := 0.0
var _has := 0.0
var _lifts := 0.0

## Out from the heart along the bore, across towards the control deck, and up.
static func rig(r: float, l: float, y := DECK) -> Vector3:
	return Vector3(0.86603 * r + 0.5 * l, y, 0.5 * r - 0.86603 * l)

func _direct() -> void:
	_silence = bool(Game.flag(&"l5_pulled"))
	# The player of cutscenes says whatever is in this list once we have begun.
	var said: Array = Story.script_data.cutscenes.cs_bore
	_whole = said.duplicate()
	said.assign(_whole.filter(func(entry: Dictionary) -> bool: return (StringName(entry.id) in FIRST) != _silence))
	if _silence:
		var gone := 0.9
		var heart := Game.level.get_node_or_null("Play/TheHeart")
		if heart and WorldFx.current and not WorldFx.current.beating:
			gone = clampf(float(heart.get("_age")), 0.0, 4.0)
		pauses = {&"bore_06": 15.0 - gone, &"bore_07": 1.3, &"bore_08": 3.4}
		tail = 1.6
	else:
		pauses = {&"bore_01": 1.7, &"bore_02": 0.75, &"bore_03": 0.8, &"bore_04": 1.9}
		tail = 3.9
	if _silence:
		_stopped()
	else:
		_decide()
	_tully.add_child(_eye)
	_eye.position = Vector3(0, 1.0, -0.15)

## Marlow at one place and, in a game for two, Moss at another.
func _people(r: float, l: float, moss_r: float, moss_l: float) -> void:
	var at := rig(r, l)
	var beside := rig(moss_r, moss_l)
	var both_ := both(at, toward(at, rig(0.0, l)), beside, toward(beside, WOUND))
	_one = both_[0]
	_one.lit(false)
	if both_[1]:
		both_[1].lit(false)
		both_[1].look(WOUND + UP * 1.2)

func _soft(from_: float, until: float, where: Vector3, color: Color, energy: float, reach: float) -> void:
	light(from_, until, where, color, energy, reach).light_volumetric_fog_energy = 0.0

# ---- before the pull -----------------------------------------------------

func _decide() -> void:
	_people(16.1, 0.0, 17.5, -1.35)
	_tully = actor(TULLY, rig(15.75, 1.55), 0.0)
	_tully.dim(0.7)
	_tully.rotation_degrees.y = toward(_tully.position, rig(16.1, 0.0))
	_one.look(WOUND + UP * 2.2)
	_one.suit.shaped.connect(_grips)
	var ring := WOUND + UP * 1.7
	out_of_eyes(rig(15.9, -0.35, 18.92), ring, {fov_to = 52.0})
	# What it is to pull.
	var says := on(&"bore_01", -0.3)
	_soft(says, on(&"bore_02", -0.35), rig(14.6, -1.2, 19.0), Color("ff9a5c"), 1.7, 3.5)
	_soft(says, on(&"bore_02", -0.35), rig(17.6, 1.4, 19.6), Color("a9c4e8"), 1.8, 4.0)
	shot(says, rig(14.1, -2.0, 18.25), rig(15.95, 0.2, 18.45), {to = rig(14.25, -1.85, 18.3), fov = 42.0, focus = 2.8})
	act(on(&"bore_01", 1.7), func() -> void: _one.look(_eye))
	# It would rather not say.
	var sums := on(&"bore_02", -0.35)
	_soft(sums, on(&"bore_03", -0.3), rig(16.6, 1.9, 19.0), Color("ffc89a"), 1.0, 3.0)
	shot(sums, rig(17.35, -0.75, 18.72), rig(15.75, 1.5, 17.95), {to = rig(17.2, -0.55, 18.66), fov = 37.0, focus = 2.7})
	# Looked down at.
	var and_ := on(&"bore_03", -0.3)
	_soft(and_, after(&"bore_03", 0.85), rig(15.0, 1.3, 19.2), Color("ffb07c"), 1.5, 3.2)
	_soft(and_, after(&"bore_03", 0.85), rig(17.4, -1.0, 19.4), Color("a9c4e8"), 1.6, 3.5)
	shot(and_, rig(15.25, 2.55, 18.28), rig(16.05, 0.15, 18.58), {to = rig(15.3, 2.42, 18.3), fov = 38.0, focus = 2.5})
	act(after(&"bore_03", 0.1), _tully.play.bind(&"sad", 0.7))
	var down := after(&"bore_03", 0.85)
	_soft(down, after(&"bore_04", 0.4), rig(16.7, 1.7, 18.9), Color("ffc89a"), 0.9, 3.0)
	shot(down, rig(16.95, 0.85, 17.98), rig(15.78, 1.52, 17.93), {to = rig(16.75, 0.95, 17.98), fov = 40.0, focus = 1.3})
	act(on(&"bore_04", -0.5), _tully.settle_into.bind(&"idle", 0.5))
	# Then with both hands.
	var steps := after(&"bore_04", 0.4)
	var near := rig(NEAR, 0.0)
	act(steps - 0.2, func() -> void:
		_one.look(ring)
		_one.walk(PackedVector3Array([near])))
	act(steps + 0.05, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_hold", 1.0, 1.0))
	_soft(steps, steps + 1.35, rig(14.9, -1.6, 19.4), Color("ff9a5c"), 1.6, 3.5)
	_soft(steps, steps + 1.35, rig(17.2, 0.9, 19.7), Color("a9c4e8"), 1.8, 3.5)
	sound(steps + 0.1, &"step_metal", near, -6.0)
	sound(steps + 0.45, &"step_metal", near, -8.0)
	shot(steps, rig(15.75, -2.45, 18.45), rig(15.3, 0.0, 18.6), {to = rig(15.6, -2.3, 18.5), fov = 42.0, focus = 2.4})
	var eyes := steps + 1.35
	act(eyes, func() -> void:
		_tully.hide()
		if i_am_moss():
			return		# Moss sees Marlow do it
		_one.hide()
		_wear_gloves())
	sound(eyes + 0.3, &"spanner_hit_metal", ring, -20.0)
	sound(eyes + 0.35, &"metal_groan", ring, -10.0)
	into_eyes(eyes, rig(16.5, 1.1, 18.8) if i_am_moss() else rig(15.72, -0.03, 18.86), ring + UP * 0.2, _stand(STAND), {fov = 64.0})
	act(finish_time() - 0.75, func() -> void:
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).tween_property(self, "_close", 0.0, 0.6))

func _bar(side: int) -> Dictionary:
	var node := Game.level.get_node("Play/TheBore").find_child("grip_d" if side else "grip_c", true, false) as Node3D
	var out := rig(0.0, 1.0, 0.0) if side else rig(0.0, -1.0, 0.0)
	# From the low corner of the handle outwards and up
	var along := (out * 0.7071 + rig(-0.385, 0.0, 0.593)).normalized()
	return {at = node.global_position - along * 0.06, along = along}

## Both hands on the two low handles, from above, thumbs inwards; seen from outside.
func _grips() -> void:
	if _hold < 0.01:
		return
	for side in 2:
		var bar := _bar(side)
		var from := _one.suit.bones.global_transform * _one.suit.at("prop_r" if side else "prop_l").origin
		var lift := (rig(1.0, 0.0, 0.0) * 0.15 + Vector3.DOWN * 0.1) * (1.0 - _hold)
		Grip.close(_one.suit, side, from.lerp(bar.at + lift, _hold), -bar.along, rig(-1.0, 0.0, 0.1), Vector3(1.0 if side else -1.0, -0.5, 0.2), minf(_hold * 1.6, 1.0))

## The same from behind the visor: Marlow's gloves as they are in play. The sleeves begin just below the picture, further forward
## than the shoulders are, or they would not reach from where one stands to pull.
func _wear_gloves() -> void:
	_gloves = HelmHands.make(self)
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(self, "_close", 1.0, 0.36)

func _pose_gloves() -> void:
	var eye := _camera.global_transform
	for side in 2:
		var bar := _bar(side)
		var out := side * 2.0 - 1.0
		var wrist := HelmHands.round_bar(side, bar.at, -bar.along, rig(-1.0, 0.0, 0.1).normalized())
		wrist.origin += wrist.basis.z * 0.014		# it is thicker than the wheel these fists were made for
		var away := eye.basis * Vector3(out * 0.12, -0.62, 0.05)
		wrist.origin += away * (1.0 - _close)
		_gloves.pose(side, eye * Vector3(out * 0.52, -0.46, -0.5) + away * 0.4 * (1.0 - _close), wrist, smoothstep(0.7, 1.0, _close) * 0.85, eye.basis * Vector3(out, -0.6, 0.2))

# ---- after it --------------------------------------------------------------

func _stopped() -> void:
	ResourceLoader.load_threaded_request(SPANNER)		# read only when it is wanted, it held the picture for 70 ms
	_people(15.95, -0.3, 17.0, -1.7)
	_tully = actor(TULLY, rig(15.0, 0.85), 0.0)
	_tully.dim(0.7)
	_tully.rotation_degrees.y = toward(_tully.position, Vector3.ZERO)
	_tully.settle_into(&"sad", 0.0)
	_one.rest = &"crouch"
	_one.play(&"crouch")
	_one.look(Vector3(4.0, 19.6, 2.0))
	_one.suit.shaped.connect(_receive)
	# The light goes out of her.
	out_of_eyes(marlow().view.camera.global_position + Vector3.UP * 0.1, Vector3(0, 21.5, 1.0), {fov_to = 64.0, ease = -2.0})
	# All of it, and none of it moving.
	light(3.9, 7.4, Vector3(-14, 34, 30), Color("a9b8d8"), 9.0, 50.0)
	_soft(3.9, 7.4, rig(16.6, 0.2, 19.6), Color("ffd0a0"), 5.0, 6.0)
	shot(3.9, Vector3(-1.5, 23.6, 34.5), Vector3(5.0, 19.2, 1.5), {to = Vector3(0.4, 22.8, 31.5), look_to = Vector3(7.5, 18.6, 3.0), fov = 52.0, fov_to = 46.0})
	# They wait for the next one.
	var count := on(&"bore_06", -3.4)
	_soft(7.4, on(&"bore_07", -0.35), rig(14.6, -1.2, 19.2), Color("a9c4e8"), 1.5, 4.0)
	_soft(7.4, on(&"bore_07", -0.35), rig(17.4, 1.2, 18.9), Color("ffc89a"), 1.5, 4.0)
	shot(7.4, rig(14.2, -1.7, 17.95), rig(15.5, 0.25, 18.04), {to = rig(14.35, -1.55, 18.0), fov = 47.0, focus = 2.1})
	act(count - 1.3, func() -> void: _one.look(WOUND))
	# Somebody has to count.
	act(count, func() -> void: _tully.rotation_degrees.y = toward(_tully.position, rig(13.0, 2.4)))
	shot(count, rig(14.62, 2.8, 17.95), rig(15.1, 0.7, 18.02), {to = rig(14.64, 2.6, 17.95), fov = 38.0, focus = 1.9})
	# A hand held out; and the spanner in it.
	var give := on(&"bore_07", -0.35)
	act(give, func() -> void:
		_tully.rotation_degrees.y = toward(_tully.position, _one.position)
		_tully.settle_into(&"idle", 0.0)
		_bring_spanner()
		_one.look(_eye)
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_asks", 1.0, 0.7))
	act(give + 0.55, func() -> void:
		_tully.play(&"point", 0.3)
		_tully._busy = 60.0)
	act(give + 1.17, func() -> void: _tully.player.speed_scale = 0.0)
	act(give + 1.35, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_has", 1.0, 0.4))
	sound(give + 1.75, &"weapon_switch", rig(15.3, 0.1, 18.0), -4.0)
	act(give + 1.95, func() -> void:
		_one.look(_spanner)
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_lifts", 1.0, 0.95))
	act(give + 2.25, func() -> void:
		_tully.player.speed_scale = 1.0
		_tully.settle_into(&"idle", 0.6))
	var eyes := on(&"bore_08", -0.8)
	_soft(give, eyes, rig(15.6, 1.9, 19.0), Color("ffd8b0"), 1.5, 3.2)
	_soft(give, eyes, rig(17.4, -1.3, 19.0), Color("a9c4e8"), 1.6, 3.5)
	shot(give, rig(16.75, 1.75, 18.1), rig(15.5, 0.2, 17.98), {to = rig(16.6, 1.6, 18.08), fov = 40.0, focus = 2.0})
	# Like this.
	act(eyes, func() -> void:
		_tully.hide()
		_one.hide()
		_spanner.hide()
		_take())
	# Moss has one too, and stands to the side
	into_eyes(eyes, rig(15.95, 1.1 if i_am_moss() else -0.2, 18.4), WOUND + UP * 0.6, _stand(15.7), {fov = 62.0})

func _stand(r: float) -> Transform3D:
	var feet := rig(r, 0.0)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(toward(feet, WOUND))), feet + Vector3.UP * 0.05)

func _bring_spanner() -> void:
	_spanner = (ResourceLoader.load_threaded_get(SPANNER) as PackedScene).instantiate()
	add_child(_spanner)
	_spanner.position = rig(15.2, 0.1, 17.7)

## Tully holds it by the end of the handle, the jaw up.
func _offered() -> Dictionary:
	var s := _tully.skeleton
	var tip := Vector3.ZERO
	for bone: String in ["claw_a2_r", "claw_b2_r", "claw_c2_r"]:
		tip += (s.global_transform * s.get_bone_global_pose(s.find_bone(bone))).origin / 3.0
	var way := ((_one.position - _tully.position) * Vector3(1, 0, 1)).normalized()
	return {at = tip, up = (Vector3.UP + way * 0.3).normalized()}

func _receive() -> void:
	if not is_instance_valid(_spanner):
		return
	var body := _one.global_transform
	var offered := _offered()
	var middle: Vector3 = offered.at + offered.up * 0.19
	var palm := (body.basis.z * 0.5 - body.basis.x * 0.8).normalized()
	# Before it is there the hand waits a little short of it and lower, open
	var waits := body * Vector3(0.24, 0.93, -0.52)
	var mine := body * Vector3(0.17, 1.1, -0.61)
	var up: Vector3 = offered.up.slerp((Vector3.UP - body.basis.z * 0.25 - body.basis.x * 0.35).normalized(), _lifts)
	var at := waits.lerp(middle, _has).lerp(mine, _lifts)
	Grip.close(_one.suit, 1, at, up, palm, Vector3(0.7, -0.8, 0.3), _asks, smoothstep(0.55, 1.0, _has))
	if _has >= 1.0:
		_put_spanner(at - up * 0.19, up)
	else:
		_put_spanner(offered.at, offered.up)

## `end` is where the end of its handle is held, `up` the way to its jaw.
func _put_spanner(end_: Vector3, up: Vector3) -> void:
	var flat := _one.global_basis.x
	flat = (flat - up * flat.dot(up)).normalized()
	_spanner.global_transform = Transform3D(Basis(up.cross(flat), flat, -up).orthonormalized(), end_ + up * HANDLE)

## Marlow's own hands, as they are in play.
func _take() -> void:
	_held = FpModel.new()
	_camera.add_child(_held)
	_held.setup(&"spanner")
	_held.play(&"equip", 0.7)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ffe9c8")
	_glow.light_energy = 0.5
	_glow.omni_range = 2.5
	_glow.light_cull_mask = WeaponHands.LAYER
	_glow.position = Vector3(-0.35, 0.45, 0.25)
	_camera.add_child(_glow)

func _process(delta: float) -> void:
	super(delta)
	if is_instance_valid(_gloves):
		_pose_gloves()

func _settle() -> void:
	_give_back()
	for node: Node in [_held, _glow]:
		if is_instance_valid(node):
			node.queue_free()
	if _silence and marlow():
		marlow().arsenal.select(&"spanner")

func _give_back() -> void:
	if _whole:
		(Story.script_data.cutscenes.cs_bore as Array).assign(_whole)
		_whole = []

func _exit_tree() -> void:
	_give_back()
