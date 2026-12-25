extends Staging
# A theft, played straight. One frame that does not move, with a robot on the right of it and a small thief on the left,
# is held for as long as it can be; Marlow's offer interrupts it; and then the same frame again, worse.
# The level gives Biscuit a clip as each line begins (topside.gd, _play_rescue). What happens between the lines is here.

const ARMS := "res://models/gear/fp_arms.glb"
const DEN := Vector2(-27.6, 8.9)
const PATH := Vector2(-26.9, 11.2)

var _biscuit: Biscuit
var _snack: MeshInstance3D
var _arms: Node3D
var _chewing := false
var _rested: Transform3D

func _direct() -> void:
	pauses = {&"bis_01": 2.7, &"bis_02": 2.9, &"bis_03": 1.2, &"bis_04": 2.2, &"bis_05": 2.0, &"bis_06": 3.9, &"bis_07": 2.6}
	tail = 3.6
	_biscuit = Game.level.get(&"biscuit")
	_rested = _biscuit._prize.transform
	var den := _floor(DEN)
	var tully := actor(TULLY, _floor(Vector2(-27.35, 10.2)), 32.0)
	lamp(den + Vector3(-2.6, 2.4, 2.6), Color("ffd9a8"), 1.6, 6.5)
	player_after = Transform3D(Basis(Vector3.UP, deg_to_rad(-118.0)), _floor(Vector2(-29.4, 9.9)))
	for p: Player in get_tree().get_nodes_in_group(&"player"):
		p.place(player_after)
	_turn(128.0)
	# Out it comes.
	shot(0.0, _floor(Vector2(-29.2, 9.95)) + Vector3.UP * 0.5, den + Vector3(0, 0.22, 0), {to = _floor(Vector2(-28.95, 9.75)) + Vector3.UP * 0.44, look_to = den + Vector3(0, 0.3, 0), fov = 36.0, fov_to = 32.0})
	# The frame.
	var from := _floor(Vector2(-30.9, 9.7)) + Vector3.UP * 0.62
	var at := den + Vector3(0.0, 0.62, 0.62)
	var theft := on(&"bis_02", -2.2)
	shot(on(&"bis_02", -2.7), from, at, {fov = 37.0})
	act(on(&"bis_02", -2.7), _turn.bind(134.0))
	act(theft, _biscuit.act.bind(&"steal", "happy"))
	act(theft + 0.68, func() -> void:
		_biscuit.hold_wrench(1)
		tully.play(&"startled", 0.1))
	act(on(&"bis_04", -1.4), func() -> void: _biscuit.model.play(&"sit_down"))
	act(on(&"bis_04", -0.7), _chew.bind(true))
	# Marlow's side of it: down on one knee, with what was in a pocket.
	var knee := _floor(Vector2(-29.0, 9.75)) + Vector3.UP * 1.0
	var aim := den + Vector3(0, 0.34, 0)
	shot(on(&"bis_05", -0.9), knee, aim, {fov = 52.0})
	act(on(&"bis_05", -0.9), func() -> void:
		_chew(false)
		_turn(121.0)
		_reach(knee, aim, Vector3(0.0, 0.03, -0.12)))
	_snack = _hard_tack()
	# The frame again.
	shot(on(&"bis_06", -2.3), from, at, {fov = 37.0})
	act(on(&"bis_06", -2.3), func() -> void:
		_arms.hide()
		_turn(134.0)
		_snack.reparent(self, false)
		_biscuit.model.play(&"sit")
		_chew(true))
	act(on(&"bis_06", 0.1), func() -> void: _biscuit.model.play(&"happy"))
	# A hand on its head; and off it goes, in front.
	var crown := den + Vector3(-0.17, 0.47, 0.1)
	var lean := crown + Vector3(-0.45, 0.36, 0.28)
	shot(on(&"bis_07", -1.2), lean, crown + Vector3(0, -0.06, 0), {fov = 56.0})
	act(on(&"bis_07", -1.2), func() -> void:
		_chew(false)
		_turn(121.0)
		_biscuit.act(&"stroke", "happy")
		_reach(lean, crown + Vector3(0, -0.06, 0), Vector3(0.11, 0.22, -0.08)))
	var eyes: Vector3 = player_after.origin + Vector3.UP * 1.85
	var ahead: Vector3 = -(player_after as Transform3D).basis.z
	shot(after(&"bis_07", 0.5), eyes - ahead * 0.5 + Vector3.DOWN * 0.25, _floor(PATH) + Vector3.UP * 0.4, {to = eyes, look_to = eyes + ahead * 8.0 + Vector3.DOWN * 0.9, fov = 52.0, fov_to = 63.0, ease = -2.0})
	act(after(&"bis_07", 0.5), func() -> void:
		_arms.hide()
		tully.hide()
		_biscuit.go(_floor(PATH)))

func _process(delta: float) -> void:
	super(delta)
	_carry()

## The wrench, and the biscuit when it has one, in the mouth rather than in front of it.
func _carry() -> void:
	var bones: Array[Node] = _biscuit.model.find_children("*", "Skeleton3D", true, false)
	var bone := (bones[0] as Skeleton3D).find_bone("mouth") if bones else -1
	if bone < 0:
		return
	var skeleton: Skeleton3D = bones[0]
	var mouth := (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).orthonormalized()
	var grip := Basis(mouth.basis.y, mouth.basis.z, mouth.basis.x)
	if _chewing:
		grip = grip * Basis(Vector3.RIGHT, sin(_time * 15.0) * 0.16) * Basis(Vector3.BACK, sin(_time * 7.5) * 0.12)
	_biscuit._prize.global_transform = Transform3D(grip, mouth.origin)
	if _biscuit._prize.get_child_count() > 5:	# the level gives it a second wrench; "both" is a wrench and a biscuit
		(_biscuit._prize.get_child(5) as Node3D).hide()
	if _snack.visible and not _arms_hold():
		_snack.global_transform = Transform3D(grip * Basis(Vector3.RIGHT, 0.5), mouth.origin + mouth.basis.y * 0.03 + mouth.basis.z * 0.035)

func _arms_hold() -> bool:
	return is_instance_valid(_arms) and _arms.visible and _arms.get_meta(&"holds", false)

func _chew(on_: bool) -> void:
	_chewing = on_
	if on_:
		Sfx.play(&"spanner_hit_metal", _biscuit.global_position, -16.0)

func _turn(yaw: float) -> void:
	_biscuit.rotation_degrees.y = yaw
	_biscuit.reset_physics_interpolation()

## Marlow's right hand, reaching. The first time it has something in it.
func _reach(eye: Vector3, look: Vector3, more: Vector3) -> void:
	var first := not is_instance_valid(_arms)
	if first:
		_arms = prop(ARMS, eye)
	_arms.show()
	_arms.set_meta(&"holds", first)
	_arms.transform = Transform3D(Basis.IDENTITY, eye).looking_at(look).translated_local(more)
	var player: AnimationPlayer = _arms.find_children("*", "AnimationPlayer", true, false)[0]
	player.play(&"use", 0.0)
	player.advance(0.294)
	player.pause()
	# The other arm stays out of it.
	var skeleton: Skeleton3D = _arms.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.set_bone_pose_scale(skeleton.find_bone("shoulder_l"), Vector3.ONE * 0.001)
	var there := _arms.position
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	if first:
		_arms.position = there - _arms.basis.y * 0.12
		t.tween_property(_arms, "position", there, 0.7).set_ease(Tween.EASE_OUT)
	else:
		for i in 3:
			t.tween_property(_arms, "position", there + _arms.basis.y * 0.035 - _arms.basis.x * 0.02, 0.5)
			t.tween_property(_arms, "position", there, 0.6)
	if first:
		_snack.show()
		_snack.reparent(_arms, false)
		_snack.transform = Transform3D(Basis(Vector3.BACK, 0.25) * Basis(Vector3.RIGHT, 0.55), Vector3(0.0, -0.118, -0.60))

func _hard_tack() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.042
	disc.bottom_radius = 0.04
	disc.height = 0.012
	m.mesh = disc
	var baked := StandardMaterial3D.new()
	baked.albedo_color = Color("c98f4e")
	baked.roughness = 0.9
	m.material_override = baked
	m.hide()
	add_child(m)
	return m

func _settle() -> void:
	_chewing = false
	_biscuit._prize.transform = _rested
	var spot := _floor(PATH)
	if _biscuit.global_position.distance_to(spot) > 1.2:
		_biscuit.global_position = spot + Vector3.UP * 0.05
		_biscuit.reset_physics_interpolation()

func _floor(at: Vector2) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 47, at.y), Vector3(at.x, 41, at.y), Layers.WORLD))
	return hit.position if hit else Vector3(at.x, 43.6, at.y)
