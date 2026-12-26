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
## The grown ones graze either side of the path; the young one ends beside the first.
const HERD: Array[Vector2] = [Vector2(2.3, -19.1), Vector2(-2.9, -19.8)]
const BESIDE := Vector2(0.85, -17.8)

var _young: Node3D
var _stone: MeshInstance3D
var _herd: Array[Node3D] = []

func _init() -> void:
	pauses = {&"gar_01": 4.2, &"gar_02": 0.7, &"gar_03": 5.0, &"gar_04": 1.8}
	tail = 4.6

func _direct() -> void:
	var tully := actor(TULLY, floor_at(1.35, -8.9), 6.0)
	tully.dim(0.7)
	# The other one is down on one knee: the size at which nobody is afraid of you.
	var pal := other(floor_at(-0.95, -8.6), -36.0, &"crouch")
	if pal:
		pal.lit(false)
		act(after(&"gar_02", 0.1), func() -> void: pal.look(_young))
	_young = prop(YOUNG, floor_at(0.2, -23.0), 180.0)
	_young.scale = Vector3.ONE * SIZE
	_blush(_young)
	_young.hide()
	_carry()
	for p in HERD:
		_herd.append(prop(WARDEN, floor_at(p.x, p.y), 135.0))
	_graze()

	# Look up.
	out_of_eyes(Vector3(0.2, 3.3, -9.4), Vector3(-1.6, 6.4, -19.0), {fov_to = 62.0})
	# Tully has seen something.
	shot(on(&"gar_02", -0.45), Vector3(-0.2, 0.8, -11.0), Vector3(1.2, 1.0, -8.9), {to = Vector3(0.0, 0.85, -10.8), fov = 34.0, focus = 2.5})
	act(on(&"gar_02", 0.3), tully.play.bind(&"point"))
	# Straight at us, and the step back one takes.
	var rush := after(&"gar_02", 0.1)
	shot(rush, Vector3(0.3, 1.85, -8.7), Vector3(0.1, 0.9, -15.0), {to = Vector3(0.3, 1.75, -8.1), look_to = Vector3(0.36, 0.3, -10.2), fov = 58.0, fov_to = 50.0, ease = -1.8})
	act(rush - 0.3, _run.bind([Vector2(0.1, -23.0), Vector2(-0.5, -17.0), Vector2(0.0, -13.0), STOP], 3.0))
	for i in 7:
		sound(rush + i * 0.36, &"biscuit_footstep", _young, -4.0 + i)
	act(rush + 2.75, _clip.bind(_young, &"sniff"))
	act(rush + 3.5, _drop)
	# What it wanted.
	act(rush + 4.1, func() -> void:
		tully.position = floor_at(1.85, -10.35)
		tully.rotation_degrees.y = toward(tully.position, Vector3(GIFT.x, 0, GIFT.y)))
	shot(rush + 4.1, Vector3(1.3, 0.42, -7.9), Vector3(0.85, 0.5, -10.1), {to = Vector3(1.2, 0.41, -8.05), look_to = Vector3(0.8, 0.5, -10.1), fov = 46.0, focus = 2.6})
	light(rush + 4.1, on(&"gar_04", -0.9), Vector3(0.9, 1.7, -8.5), Color("ffd2bc"), 1.3, 3.6)
	act(rush + 4.4, _clip.bind(_young, &"idle_curious", true))
	sound(rush + 4.6, &"biscuit_idle", _young)
	act(after(&"gar_03", 0.2), _clip.bind(_young, &"happy", true))
	sound(after(&"gar_03", 0.2), &"biscuit_happy", _young)
	# When she's well.
	var wide := on(&"gar_04", -0.9)
	shot(wide, Vector3(-1.6, 1.8, -24.4), Vector3(0.5, 0.9, -10.5), {to = Vector3(-1.4, 2.2, -25.2), fov = 44.0, fov_to = 47.0})
	act(wide, _run.bind([Vector2(0.2, -11.4), Vector2(0.0, -14.2), Vector2(0.1, -16.4), BESIDE], 3.0))
	act(wide + 1.2, _clip.bind(_herd[0], &"bow"))
	act(wide + 3.0, _clip.bind(_young, &"happy", true))
	sound(wide + 1.6, &"warden_song", _herd[0], -6.0)
	# A pebble; and the way on.
	var on_ := after(&"gar_04", 1.5)
	act(on_, tully.hide)
	into_eyes(on_, Vector3(0.36, 1.5, -8.05), Vector3(GIFT.x, 0.0, GIFT.y), Transform3D(Basis.IDENTITY, floor_at(AFTER.x, AFTER.y) + Vector3.UP * 0.05), {fov = 46.0, ease = -2.2})

func _graze() -> void:
	_herd[0].rotation_degrees.y = toward(Vector3(HERD[0].x, 0, HERD[0].y), Vector3(BESIDE.x, 0, BESIDE.y))
	for old in _herd:
		_clip(old, &"idle", true)

## The pebble stays where it was put. The herd grazes on until nobody is looking.
func _settle() -> void:
	_young.show()
	_young.position = floor_at(BESIDE.x, BESIDE.y)
	_young.rotation_degrees.y = toward(_young.position, Vector3(HERD[0].x, 0, HERD[0].y))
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

## At a gallop over the ground, slowing at the last.
func _run(way: Array, seconds: float) -> void:
	_young.show()
	_clip(_young, &"run", true)
	var line := Curve2D.new()
	for p: Vector2 in way:
		line.add_point(p)
	for i in range(1, way.size() - 1):
		var along: Vector2 = (way[i + 1] - way[i - 1]) * 0.18
		line.set_point_in(i, -along)
		line.set_point_out(i, along)
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_method(func(k: float) -> void:
		var p := line.sample_baked(k * line.get_baked_length(), true)
		var before := line.sample_baked(maxf(k - 0.02, 0.0) * line.get_baked_length(), true)
		_young.position = floor_at(p.x, p.y)
		if p.distance_to(before) > 0.02:
			_young.rotation.y = lerp_angle(_young.rotation.y, atan2(before.x - p.x, before.y - p.y), 0.2), 0.0, 1.0, seconds)
