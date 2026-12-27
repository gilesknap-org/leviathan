extends "res://cutscenes/own_eyes.gd"
# A joke about a wreck, told until the bolts in the bucket jump. The knock is the level's, 1.9 s after the tag
# has been read out (l2_workings.gd). The plate hangs at (15.4, -7.9, 85.2), its near end by (16.2, 85.6); the bucket stands
# at (17.55, 84.9) and the tag on its post before it.

const KNOCK := 1.9
const BUCKET := Vector3(17.55, -8.8, 84.9)
const TAG := Vector3(17.6, -8.0, 84.6)
## Marlow and Tully either side of the bucket, Marlow by the plate, and Moss.
const MARLOW := Vector3(17.05, -8.8, 83.65)
const BESIDE := Vector3(18.05, -8.8, 83.95)
const BY_PLATE := Vector3(16.2, -8.8, 84.95)
## Clear of the trolley with the bottles, at (19.1, 83.4).
const MOSS := Vector3(18.35, -8.8, 82.55)
const PUMP := Vector3(14.9, -7.5, 86.4)

## How firmly Marlow's hand lies on the edge of the plate.
var _hand := 0.0

func _init() -> void:
	pauses = {&"pump_01": 2.7, &"pump_02": 0.75, &"pump_03": 0.7, &"pump_05": 4.6}
	tail = 5.0

func _direct() -> void:
	var tully := actor(TULLY, Vector3(18.35, -8.8, 82.85), 170.0)
	tully.hide()
	var pair := both(MARLOW + Vector3(0.35, 0, -2.1), 175.0, MOSS, 140.0)
	var caller := pair[0]
	# Moss stands behind them: two pictures are cut wider, so that the helmet is in them.
	var more := 1.0 if pair[1] else 0.0
	var people := pair.filter(func(p: CoopExtra) -> bool: return p != null)
	for p: CoopExtra in people:
		p.hide()
		p.look(PUMP)
	caller.suit.shaped.connect(_on_plate.bind(caller))
	var bolts := _bolts()
	var there := on(&"pump_01", -0.75)
	var most := on(&"pump_02", -0.3)
	var rest := on(&"pump_02", 1.75)
	var how := on(&"pump_03", -0.45)
	var tag := on(&"pump_04", -0.35)
	var bucket := after(&"pump_04", 0.5)
	var that := on(&"pump_05", -1.35)
	var still := after(&"pump_05", 0.7)
	var mine := Coop.number(marlow())
	var last := Transform3D(Basis(Vector3.UP, deg_to_rad(66.0 if mine == 0 else 80.0)), (MARLOW if mine == 0 else MOSS) + Vector3.UP * 0.05)

	# Marlow looks up, and there it is.
	var eye := marlow().view.camera
	out_of_eyes(eye.global_position + (Vector3(18.0, -7.0, 82.4) - eye.global_position).limit_length(0.7), Vector3(15.0, -7.6, 86.4), {fov_to = 58.0, ease = -1.8})
	# Two come to look at it.
	shot(there, Vector3(15.5, -6.84, 86.05), Vector3(17.45, -7.5, 83.6), {to = Vector3(15.68, -6.8, 85.95), fov = 46.0, fov_to = 43.0, focus = 3.0, ease = 1.0})
	light(there, how, Vector3(16.4, -6.2, 84.6), Color("ffdcb0"), 0.9, 4.0)
	act(there, func() -> void:
		tully.show()
		for p: CoopExtra in people:
			p.show()
		caller.rest = &"idle"
		caller.walk(PackedVector3Array([MARLOW]))
		caller.suit.clips.advance(0.3)		# in full step at the cut
		tully.walk(PackedVector3Array([BESIDE]))
		tully.player.advance(0.3))
	act(on(&"pump_01", 0.9), caller.look.bind(PUMP + Vector3(1.6, 1.0, 0.6)))
	# Most of it.
	shot(most, Vector3(16.3, -7.7, 84.8), Vector3(18.0, -7.95 + 0.17 * more, 84.15), {to = Vector3(16.42, -7.72, 84.72), fov = 44.0 + 7.0 * more, fov_to = 41.0 + 8.0 * more, focus = 1.9, ease = 1.0})
	act(most, func() -> void:
		caller.look(BESIDE + Vector3(0, 1.0, 0))
		tully.rotation_degrees.y = toward(BESIDE, Vector3(16.5, 0, 84.6)))
	# The rest.
	shot(rest, Vector3(19.85, -7.85, 85.75), Vector3(17.5, -7.87, 84.1), {to = Vector3(19.7, -7.9, 85.65), fov = 50.0, fov_to = 47.0, ease = 1.0})
	act(rest, func() -> void:
		tully.rotation_degrees.y = toward(BESIDE, BUCKET)
		tully.play(&"point", 0.0)
		for p: CoopExtra in people:
			p.look(BUCKET + Vector3.UP * 0.3))
	# Marlow has found the plate; Tully finds the tag.
	shot(how, Vector3(13.9, -7.6, 83.2), Vector3(16.45, -7.55, 84.8), {to = Vector3(14.12, -7.6, 83.3), fov = 45.0, fov_to = 43.0, ease = 1.0})
	act(how, func() -> void:
		caller.position = BY_PLATE + Vector3(0.35, 0, -0.5)
		caller.walk(PackedVector3Array([BY_PLATE]))
		caller.suit.clips.advance(0.3)
		caller.look(Vector3(15.2, -7.6, 85.3))
		tully.position = Vector3(17.85, -8.8, 83.95)
		tully.rotation_degrees.y = toward(tully.position, TAG))
	act(how + 0.4, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_hand", 1.0, 0.45))
	act(how + 0.42, func() -> void: create_tween().tween_property(caller, "rotation_degrees:y", toward(BY_PLATE, Vector3(15.3, 0, 85.8)), 0.4))
	shot(tag, Vector3(17.15, -7.66, 85.42), Vector3(17.8, -7.88 + 0.22 * more, 84.05), {to = Vector3(17.22, -7.7, 85.32), fov = 38.0 + 6.0 * more, fov_to = 35.0 + 7.0 * more, focus = 1.5, ease = 1.0})
	# A step aside while out of the picture: otherwise the one helmet stands on the other.
	if pair[1]:
		act(tag, pair[1].set.bind("position", MOSS + Vector3(-0.65, 0, 0)))
		act(still, pair[1].set.bind("position", MOSS))
	light(tag, bucket, Vector3(17.2, -7.2, 84.7), Color("ffdcb0"), 0.7, 2.4)
	# Nobody says anything. Look in the bucket.
	shot(bucket, BUCKET + Vector3(0.42, 0.78, -0.62), BUCKET + Vector3(0, 0.24, 0), {to = BUCKET + Vector3(0.3, 0.68, -0.48), fov = 34.0, ease = 1.0})
	act(after(&"pump_04", KNOCK + 0.1), _jump.bind(bolts, 0.08))
	act(after(&"pump_04", KNOCK + 0.46), _jump.bind(bolts, 0.045))
	sound(after(&"pump_04", KNOCK + 0.12), &"casing", BUCKET, 2.0)
	sound(after(&"pump_04", KNOCK + 0.5), &"casing", BUCKET, -3.0)
	# Both were looking at it.
	shot(that, Vector3(17.6, -7.85, 85.95), Vector3(17.55, -7.45, 83.8), {to = Vector3(17.57, -7.83, 85.8), look_to = Vector3(17.55, -7.4, 83.8), fov = 52.0, fov_to = 50.0, ease = 1.0})
	light(that, still, Vector3(17.5, -6.7, 85.4), Color("ffdcb0"), 0.8, 3.2)
	act(that, func() -> void:
		_hand = 0.0
		caller.position = MARLOW
		caller.rotation_degrees.y = toward(MARLOW, BUCKET)
		tully.position = BESIDE
		tully.rotation_degrees.y = toward(BESIDE, BUCKET)
		tully.play(&"idle", 0.0)
		for p: CoopExtra in people:
			p.look(BUCKET + Vector3.UP * 0.3))
	act(that + 0.75, caller.look.bind(BESIDE + Vector3(0, 1.0, 0)))
	act(after(&"pump_05", 0.05), func() -> void:
		for p: CoopExtra in people:
			p.look(PUMP))
	# Pump Four, not moving. The console with the fuse on it is across the room.
	var rig := Node3D.new()
	add_child(rig)
	shot(still, Vector3.ZERO, Vector3(0, 0, -8), {ride = rig, fov = 50.0, fov_to = Settings.vertical_fov(), ease = -2.0})
	var from := Vector3(17.9, -6.95, 81.1) if pair[1] else Vector3(19.3, -7.05, 81.7)
	act(still - 0.05, _slip_in.bind(rig, last, from, 0.0))
	act(still, func() -> void:
		caller.rotation_degrees.y = toward(MARLOW, PUMP)
		tully.rotation_degrees.y = toward(BESIDE, PUMP)
		create_tween().tween_method(func(k: float) -> void: _slip_in(rig, last, from, k), 0.0, 1.0, finish_time() - still))
	act(still + 1.6, caller.look.bind(MARLOW + Vector3(-3.0, 1.6, -1.3)))
	if mine == 0:
		player_after = last

## From `a`, behind the two of them, round Marlow's right shoulder, and in behind the glass. `k` from 0 to 1.
func _slip_in(rig: Node3D, there: Transform3D, a: Vector3, k: float) -> void:
	k = smoothstep(0.0, 1.0, clampf(k * 1.25 - 0.22, 0.0, 1.0)) + 0.03 * minf(k * 3.0, 1.0) * (1.0 - k)
	var eye := there.origin + Vector3.UP * PlayerMotor.EYE
	var c := eye + there.basis * Vector3(0.95, 0.05, -0.05)
	var at := a.lerp(c, k).lerp(c.lerp(eye, k), k)
	var to := Basis.looking_at(PUMP + Vector3(0.8, -0.1, -0.4) - a).get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), smoothstep(0.35, 1.0, k))
	rig.global_transform = Transform3D(Basis(to), at)

## The left hand over the upper edge of the plate, which runs from (16.31, 85.74) to (14.59, 84.75) at y -7.6.
func _on_plate(who: CoopExtra) -> void:
	if _hand < 0.01:
		return
	who.suit.reach(&"arm", 0, who.to_local(Vector3(16.12, -7.56, 85.55)), Vector3(-0.8, -0.5, 0.3), _hand)

func _settle() -> void:
	if Coop.number(marlow()) == 1:
		marlow().place(Transform3D(Basis(Vector3.UP, deg_to_rad(80.0)), MOSS + Vector3.UP * 0.05))

## Loose ones on top of the bucket's own, which cannot move.
func _bolts() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("5a3524")
	paint.metallic = 0.5
	paint.roughness = 0.6
	for i in 7:
		var bolt := Node3D.new()
		add_child(bolt)
		bolt.position = BUCKET + Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * (0.03 + 0.012 * i) + Vector3.UP * (0.285 + 0.008 * (i % 3))
		bolt.rotation = Vector3(PI / 2 + sin(i * 1.7) * 0.25, i * 0.9, 0)
		for size: Vector3 in [Vector3(0.012, 0.13, 0.0), Vector3(0.024, 0.02, 0.062)]:
			var tube := CylinderMesh.new()
			tube.top_radius = size.x
			tube.bottom_radius = size.x
			tube.height = size.y
			tube.radial_segments = 6 if size.z else 10
			tube.material = paint
			var mesh := MeshInstance3D.new()
			mesh.mesh = tube
			mesh.position.y = size.z
			bolt.add_child(mesh)
		out.append(bolt)
	return out

func _jump(bolts: Array[Node3D], height: float) -> void:
	for i in bolts.size():
		var b := bolts[i]
		var floor_at := b.position.y
		var hop := create_tween()
		hop.tween_property(b, "position:y", floor_at + height * (0.5 + 0.5 * absf(sin(i * 2.1))), 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		hop.tween_property(b, "position:y", floor_at, 0.09).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		hop.parallel().tween_property(b, "rotation:y", b.rotation.y + 0.5 * sin(i * 3.3), 0.16)
