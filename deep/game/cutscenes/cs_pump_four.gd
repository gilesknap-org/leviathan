extends Staging
# A joke about a wreck, told until the bolts in the bucket jump. The knock is the level's, 1.9 s after the tag
# has been read out (l2_workings.gd). The plate hangs at (15.4, -7.9, 85.2), the bucket stands at (17.55, 84.9).

const KNOCK := 1.9
const BUCKET := Vector3(17.55, -8.8, 84.9)

func _init() -> void:
	pauses = {&"pump_01": 2.0, &"pump_02": 0.7, &"pump_05": 4.6}
	tail = 3.4

func _direct() -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var eye := player.view.camera
	var tully := actor(TULLY, Vector3(16.1, -8.8, 83.9), -128.0)
	tully.hide()
	var pal := other(Vector3(18.55, -8.8, 85.75), 50.0)
	if pal:
		pal.look(Vector3(15.4, -7.9, 85.2))
		act(after(&"pump_04", 0.5), pal.look.bind(BUCKET))
		act(after(&"pump_05", 0.35), pal.look.bind(Vector3(15.3, -6.6, 86.4)))
	var bolts := _bolts()
	# Marlow looks up, and there it is.
	shot(0.0, eye.global_position, eye.global_position - eye.global_basis.z * 3.0, {to = Vector3(18.4, -6.9, 82.0), look_to = Vector3(14.9, -7.6, 86.6), fov = eye.fov, fov_to = 58.0, ease = -2.0})
	# Most of it.
	shot(on(&"pump_02", -0.35), Vector3(18.75, -8.2, 83.35), Vector3(16.75, -8.05, 84.4), {to = Vector3(18.6, -8.25, 83.45), fov = 44.0})
	act(on(&"pump_02", -0.35), tully.show)
	act(on(&"pump_02", 1.9), tully.play.bind(&"point"))
	# The tag, over Tully's shoulder.
	shot(on(&"pump_03", -0.3), Vector3(17.3, -7.35, 82.0), Vector3(15.6, -7.85, 85.0), {to = Vector3(17.0, -7.5, 82.6), fov = 38.0})
	act(on(&"pump_03", -0.3), func() -> void:
		tully.position = Vector3(16.95, -8.8, 84.0)
		tully.rotation_degrees.y = 128.0)
	# Nobody says anything. Look in the bucket.
	shot(after(&"pump_04", 0.5), BUCKET + Vector3(0.42, 0.78, -0.62), BUCKET + Vector3(0, 0.24, 0), {to = BUCKET + Vector3(0.3, 0.68, -0.48), fov = 34.0, ease = 1.0})
	act(after(&"pump_04", KNOCK + 0.1), _jump.bind(bolts, 0.08))
	act(after(&"pump_04", KNOCK + 0.46), _jump.bind(bolts, 0.045))
	sound(after(&"pump_04", KNOCK + 0.12), &"casing", BUCKET, 2.0)
	sound(after(&"pump_04", KNOCK + 0.5), &"casing", BUCKET, -3.0)
	# Tully was looking at it too.
	shot(on(&"pump_05", -1.3), Vector3(17.9, -7.95, 85.15), Vector3(16.5, -7.85, 84.0), {to = Vector3(17.65, -7.9, 84.95), fov = 34.0})
	act(on(&"pump_05", -1.3), func() -> void:
		tully.position = Vector3(16.5, -8.8, 84.0)
		tully.rotation_degrees.y = -130.0
		tully.play(&"idle_look", 0.0))
	# Pump Four, not moving.
	shot(after(&"pump_05", 0.35), Vector3(20.3, -7.3, 81.4), Vector3(15.3, -7.6, 86.4), {to = Vector3(20.8, -7.1, 81.0), fov = 52.0})
	# The console with the fuse on it is across the room.
	player_after = Transform3D(Basis(Vector3.UP, deg_to_rad(66.0)), Vector3(16.8, -8.75, 83.0))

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
