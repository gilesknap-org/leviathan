extends "res://cutscenes/own_eyes.gd"
# Everything that ever ran at Marlow meant to kill. This one has brought a pebble.
# It is not Biscuit: one of the herd's young, bigger, with rose-coloured frills.

const YOUNG := "res://models/people/biscuit.glb"
const WARDEN := "res://models/creatures/warden.glb"
const SIZE := 1.5
## Where it stops, and where the pebble comes to lie.
const STOP := Vector2(0.35, -10.3)
const GIFT := Vector2(0.38, -9.62)
const AFTER := Vector2(0.3, -8.3)
## Where Marlow kneels to it, and the seconds its rush takes.
const KNEEL := Vector2(-0.75, -9.3)
const RUSH := 3.5
## How fast it goes over the ground in its own run.
const PACE := 2.07 * SIZE
## The grown ones graze either side of the path; the young one ends beside the first.
const HERD: Array[Vector2] = [Vector2(2.3, -19.1), Vector2(-2.9, -19.8)]
const BESIDE := Vector2(0.85, -17.8)

var _young: Node3D
var _stone: MeshInstance3D
var _herd: Array[Node3D] = []
var _marlow: CoopExtra
## How far Marlow's hand is held out to it.
var _offer := 0.0

func _init() -> void:
	pauses = {&"gar_01": 4.2, &"gar_02": 0.7, &"gar_03": 5.0, &"gar_04": 1.8}
	tail = 4.6

func _direct() -> void:
	var tully := actor(TULLY, floor_at(1.35, -8.9), 6.0)
	tully.dim(0.85)
	# The other one is down on one knee: the size at which nobody is afraid of you.
	var eye := marlow().global_position
	var cast := both(floor_at(eye.x, eye.z), 0.0, floor_at(-1.05, -8.5), -36.0, &"crouch")
	_marlow = cast[0]
	var moss := cast[1]
	for one: CoopExtra in cast:
		if one:
			one.lit(false)
	_marlow.suit.shaped.connect(_hold_out)
	_marlow.look(Vector3(-1.6, 5.0, -19.0))
	if moss:
		act(after(&"gar_02", 0.1), func() -> void: moss.look(_young))
	_young = prop(YOUNG, floor_at(0.2, -23.0), 180.0)
	_young.scale = Vector3.ONE * SIZE
	_blush(_young)
	_young.hide()
	_carry()
	for p in HERD:
		_herd.append(prop(WARDEN, floor_at(p.x, p.y), 135.0))
	_graze()

	# Look up. The eye stays behind while Marlow walks on into it.
	out_of_eyes(Vector3(1.05, 2.15, eye.z + 0.7), Vector3(-0.7, 3.0, -19.0), {fov_to = 60.0, ease = -1.5})
	act(1.3, _marlow.walk.bind(PackedVector3Array([floor_at(AFTER.x, AFTER.y)])))
	# Tully has seen something.
	shot(on(&"gar_02", -0.45), Vector3(0.05, 1.05, -11.9), Vector3(0.85, 1.32, -8.5), {to = Vector3(0.15, 1.1, -11.5), fov = 40.0, focus = 3.3})
	light(on(&"gar_02", -0.45), after(&"gar_02", 0.1), Vector3(-0.6, 2.3, -10.6), Color("ffe2cc"), 1.6, 5.0)
	act(on(&"gar_02", -0.45), func() -> void:
		_marlow.position = floor_at(AFTER.x, AFTER.y)
		_marlow.walk(PackedVector3Array())
		_marlow.play(&"idle"))
	act(on(&"gar_02", 0.3), tully.play.bind(&"point"))
	act(on(&"gar_02", 0.7), func() -> void: _marlow.look(Vector3(0.0, 0.8, -16.0)))
	# Straight at us, and the step back one takes.
	var rush := after(&"gar_02", 0.1)
	var there := rush + RUSH - 0.3
	shot(rush, Vector3(0.3, 1.85, -8.7), Vector3(0.1, 0.9, -15.0), {to = Vector3(0.3, 1.75, -8.1), look_to = Vector3(0.36, 0.3, -10.2), fov = 58.0, fov_to = 50.0, ease = -1.8})
	act(rush, _marlow.hide)
	act(rush - 0.3, _run.bind([Vector2(0.1, -21.5), Vector2(-0.5, -17.0), Vector2(0.0, -13.0), STOP], RUSH))
	for i in 9:
		sound(rush + i * 0.36, &"biscuit_footstep", _young, -4.0 + i)
	act(there + 0.1, _clip.bind(_young, &"sniff"))
	act(there + 0.85, _drop)
	# What it wanted.
	var gift := there + 1.45
	act(gift, func() -> void:
		tully.position = floor_at(1.75, -10.4)
		tully.rotation_degrees.y = toward(tully.position, Vector3(GIFT.x, 0, GIFT.y))
		_marlow.position = floor_at(KNEEL.x, KNEEL.y)
		_marlow.rotation_degrees.y = toward(_marlow.position, Vector3(STOP.x, 0, STOP.y))
		_marlow.rest = &"crouch"
		_marlow.play(&"crouch")
		_marlow.look(_young)
		_marlow.show())
	shot(gift, Vector3(1.75, 0.82, -6.75), Vector3(0.42, 0.72, -10.0), {to = Vector3(1.5, 0.78, -7.0), fov = 36.0, focus = 3.8, ease = 1.0})
	light(gift, on(&"gar_04", -0.9), Vector3(0.9, 1.9, -8.0), Color("ffd8c0"), 1.9, 4.6)
	act(gift + 0.6, _hold.bind(1.0, 0.9))
	act(after(&"gar_03", 1.0), _hold.bind(0.0, 0.8))
	act(gift + 0.3, _clip.bind(_young, &"idle_curious", true))
	sound(gift + 0.5, &"biscuit_idle", _young)
	act(after(&"gar_03", 0.2), _clip.bind(_young, &"happy", true))
	sound(after(&"gar_03", 0.2), &"biscuit_happy", _young)
	# When she's well.
	var wide := on(&"gar_04", -0.9)
	shot(wide, Vector3(-1.5, 1.75, -23.6), Vector3(0.45, 1.05, -9.5), {to = Vector3(-1.45, 2.1, -24.6), fov = 36.0, fov_to = 41.0, ease = 1.0})
	light(wide, after(&"gar_04", 1.5), Vector3(0.6, 2.6, -10.6), Color("ffe2cc"), 2.6, 5.5)
	act(wide, func() -> void:
		_marlow.position = floor_at(AFTER.x, AFTER.y)
		_marlow.rotation_degrees.y = 0.0
		_marlow.rest = &"idle"
		_marlow.play(&"idle")
		tully.position = floor_at(1.45, -8.9)
		tully.rotation_degrees.y = 8.0)
	act(wide, _run.bind([Vector2(0.2, -11.4), Vector2(0.0, -14.2), Vector2(0.1, -16.4), BESIDE], 3.0))
	act(wide + 1.2, _clip.bind(_herd[0], &"bow"))
	act(wide + 3.0, _clip.bind(_young, &"happy", true))
	sound(wide + 1.6, &"warden_song", _herd[0], -6.0)
	# A pebble; and the way on.
	var on_ := after(&"gar_04", 1.5)
	act(on_, func() -> void:
		_marlow.hide()
		tully.hide())
	into_eyes(on_, Vector3(0.36, 1.5, -8.05), Vector3(GIFT.x, 0.0, GIFT.y), Transform3D(Basis.IDENTITY, floor_at(AFTER.x, AFTER.y) + Vector3.UP * 0.05), {fov = 46.0, ease = -2.2})

func _hold(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_offer", to, seconds)

## An open hand, low, palm up.
func _hold_out() -> void:
	var suit := _marlow.suit
	suit.reach(&"arm", 1, Vector3(0.12, 0.62, -0.78), Vector3(0.7, -0.6, 0.3), _offer)
	suit.hold(1, Basis(Vector3.BACK, -PI * 0.5), _offer, false)

func _graze() -> void:
	_herd[0].rotation_degrees.y = toward(Vector3(HERD[0].x, 0, HERD[0].y), Vector3(BESIDE.x, 0, BESIDE.y))
	for old in _herd:
		_clip(old, &"idle", true)

## The pebble stays where it was put. The herd grazes on until nobody is looking.
func _settle() -> void:
	_young.show()
	_young.position = floor_at(BESIDE.x, BESIDE.y)
	_young.rotation_degrees.y = toward(_young.position, Vector3(HERD[0].x, 0, HERD[0].y))
	_legs().speed_scale = 1.0
	_clip(_young, &"idle", true)
	_graze()
	for one: Node3D in _herd + [_young]:
		one.reparent(Game.level)
		one.add_child(_body(0.3 if one == _young else 0.85))
		var seen := VisibleOnScreenNotifier3D.new()
		seen.aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 3.2, 4))
		one.add_child(seen)
		seen.screen_exited.connect(one.queue_free)
	if is_instance_valid(_stone):
		_stone.queue_free()
	var kept := _pebble()
	kept.name = "Pebble"
	Game.level.add_child(kept)
	kept.global_position = floor_at(GIFT.x, GIFT.y) + Vector3.UP * 0.03

func _body(radius: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = radius
	round_.height = 2.0
	shape.shape = round_
	shape.position.y = 1.0
	body.add_child(shape)
	return body

func _pebble() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.062
	ball.height = 0.078
	m.mesh = ball
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color("5d8f94")
	wet.roughness = 0.12
	wet.emission_enabled = true
	wet.emission = Color("5fe0cc")
	wet.emission_energy_multiplier = 0.15
	m.material_override = wet
	return m

func _carry() -> void:
	var bones: Skeleton3D = _young.find_children("*", "Skeleton3D", true, false)[0]
	var mouth := BoneAttachment3D.new()
	bones.add_child(mouth)
	mouth.bone_name = "mouth"
	_stone = _pebble()
	_stone.scale = Vector3.ONE / SIZE
	mouth.add_child(_stone)

func _drop() -> void:
	var from := _stone.global_position
	_stone.reparent(self)
	_stone.scale = Vector3.ONE
	_stone.global_position = from
	create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).tween_property(_stone, "global_position", floor_at(GIFT.x, GIFT.y) + Vector3.UP * 0.03, 0.4)
	Sfx.play(&"domino", from, -4.0)

func _blush(who: Node3D) -> void:
	var frills := who.find_child("frills", true, false) as MeshInstance3D
	if not frills:
		return
	var m: BaseMaterial3D = (frills.get_active_material(0) as BaseMaterial3D).duplicate()
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = Color("ff7fa8")
	m.albedo_color = Color("ffb0c8")
	frills.material_override = m

func _clip(who: Node3D, clip: StringName, round_and_round := false) -> void:
	var player: AnimationPlayer = who.find_children("*", "AnimationPlayer", true, false)[0]
	if player.has_animation(clip):
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if round_and_round else Animation.LOOP_NONE
		player.play(clip, 0.25)
		if not round_and_round and player.has_animation(&"idle"):
			player.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
			player.queue(&"idle")

func _legs() -> AnimationPlayer:
	return _young.find_children("*", "AnimationPlayer", true, false)[0]

## At a gallop over the ground, slowing at the last; its legs go as fast as it does.
func _run(way: Array, seconds: float) -> void:
	_young.show()
	_clip(_young, &"run", true)
	var legs := _legs()
	var line := Curve2D.new()
	for p: Vector2 in way:
		line.add_point(p)
	for i in range(1, way.size() - 1):
		var along: Vector2 = (way[i + 1] - way[i - 1]) * 0.18
		line.set_point_in(i, -along)
		line.set_point_out(i, along)
	var long := line.get_baked_length()
	var first := line.sample_baked(0.4)
	_young.position = floor_at(way[0].x, way[0].y)
	_young.rotation.y = atan2(way[0].x - first.x, way[0].y - first.y)
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		# Even, but for the last third
		var gone := (k if k < 0.7 else 0.7 + 0.3 * (1.0 - pow(1.0 - (k - 0.7) / 0.3, 2.0)) * 0.5) / 0.85
		var speed := long / seconds / 0.85 * (1.0 if k < 0.7 else (1.0 - (k - 0.7) / 0.3))
		var p := line.sample_baked(gone * long, true)
		var before := line.sample_baked(maxf(gone * long - 0.25, 0.0), true)
		_young.position = floor_at(p.x, p.y)
		legs.speed_scale = maxf(speed / PACE, 0.35)
		if p.distance_to(before) > 0.02:
			_young.rotation.y = lerp_angle(_young.rotation.y, atan2(before.x - p.x, before.y - p.y), 0.2), 0.0, 1.0, seconds)
	t.tween_callback(func() -> void: legs.speed_scale = 1.0)
