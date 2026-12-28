extends "res://cutscenes/own_eyes.gd"
# The arches, seen as nobody down here has seen them: all at once. Tully has counted them and is content; the
# camera is not. Nobody says what they look like.
# Eleven pairs ring the Bore from y 21 down to -34. The lift sinks through a hole in the floor, y -36, into a pit 8 m to
# each side, with the last two pairs at -40 and -45. Seen from inside the lift, the second of those runs in and out of the
# rock: no picture looks west while the lift is lower than -43.

const FLOOR := -36.0
## On the lift: at the rail of its north side, in the gap beside it, and at the east rail.
const MARLOW := Vector3(-1.95, 0, -2.16)
const BESIDE := Vector3(-0.95, 0, -1.85)
const MOSS := Vector3(2.12, 0, 1.35)

var _lift: WorkingsLift
var _player: Player
## The scene drives the lift itself, every picture, so that nothing on it trembles.
var _y := 0.0
var _speed := 1.8
var _bulb: MeshInstance3D
## Where along the north rail Marlow has a hand.
var _hold := -2.22

func _init() -> void:
	pauses = {&"lift_01": 3.3, &"lift_02": 0.75, &"lift_03": 0.45, &"lift_04": 0.6, &"lift_05": 2.9}
	tail = 6.6

func _direct() -> void:
	_lift = Game.level.get_node("Play/Lift")
	_player = marlow()
	_y = _lift.position.y
	_speed = _lift._pace
	_lift.set_physics_process(false)
	_lift.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tully := actor(TULLY, BESIDE, 14.0, &"tully", _lift)
	var pair := both(MARLOW, 0.0, MOSS, -90.0, &"lookout", _lift)
	var caller := pair[0]
	var people: Array[Node3D] = [tully, caller]
	if pair[1]:
		people.append(pair[1])
	for p in people:
		p.hide()
		if p is CoopExtra:
			(p as CoopExtra).look(Vector3(-6.0, 3.3, -7.0))
	if pair[1]:
		pair[1].look(Vector3(9.0, 2.6, 0.0))
	caller.suit.shaped.connect(_on_rail.bind(caller))
	_hang_lamp()
	var temple := on(&"lift_01", -0.55)
	var count := on(&"lift_02", -0.45)
	var pairs := on(&"lift_02", 2.75)
	var so := on(&"lift_03", -0.3)
	var nothing := on(&"lift_04", -0.25)
	var all := on(&"lift_05", -2.3)

	var front := lamp(Vector3(-2.3, 2.5, -4.6), Color("ffdcb0"), 0.0, 5.0, _lift)
	_loops.append(front)
	act(temple, front.set.bind("light_energy", 1.5))
	act(so, front.set.bind("light_energy", 0.5))
	act(all, front.hide)
	# The way they came, closing overhead.
	var eye := _player.view.camera
	var here := _lift.global_transform.affine_inverse()
	var from := here * eye.global_position
	shot(0.0, from, from - here.basis * eye.global_basis.z * 8.0, {to = Vector3(0.7, 1.7, 1.2), look_to = Vector3(-0.2, 9.0, -1.0), ride = _lift, fov = eye.fov, fov_to = 58.0, ease = -1.8})
	act(1.2, func() -> void: create_tween().tween_property(self, "_speed", 0.8, 1.2))
	# A temple, says Halden.
	shot(temple, Vector3(-3.5, 1.35, -5.6), Vector3(-1.25, 1.35, -1.6), {to = Vector3(-2.7, 1.75, -5.7), look_to = Vector3(-1.3, 1.4, -1.6), ride = _lift, fov = 44.0, fov_to = 40.0, ease = 1.0})
	act(temple, func() -> void:
		_sink(-39.2, 0.8)
		for p in people:
			p.show())
	act(after(&"lift_01", -1.3), caller.look.bind(BESIDE + Vector3(0, 1.0, 0)))
	# A lamp and two people, let down between the ribs of something.
	shot(count, Vector3(0.6, -47.6, -6.4), Vector3(0.0, -39.0, -0.4), {to = Vector3(-0.5, -46.9, -6.5), look_to = Vector3(0.0, -40.2, -0.4), fov = 66.0, fov_to = 60.0, ease = 1.0})
	act(count, func() -> void:
		_sink(-38.9, 1.0)
		front.position.y = 0.3
		front.light_energy = 0.6
		caller.look(Vector3(-2.0, -3.0, -6.0)))
	# Tully likes counting.
	shot(pairs, Vector3(-0.1, 1.15, -4.0), Vector3(-0.55, 0.95, -1.9), {to = Vector3(-0.2, 1.1, -3.85), look_to = Vector3(-0.6, 0.95, -1.9), ride = _lift, fov = 32.0, fov_to = 30.0, focus = 2.3, ease = 1.0})
	act(pairs, func() -> void:
		_sink(-39.6, 0.8)
		tully.rotation_degrees.y = -14.0
		caller.look(BESIDE + Vector3(0, 1.0, 0)))
	# So? As Tully sees it, from down there.
	shot(so, Vector3(-0.42, 1.15, -1.9), Vector3(-1.95, 1.5, -2.2), {to = Vector3(-0.5, 1.17, -1.92), ride = _lift, fov = 50.0, focus = 1.5, ease = 1.0})
	act(so, tully.hide)
	act(nothing - 0.02, tully.show)
	act(so, func() -> void:
		_sink(-40.3, 0.8)
		_hold = -1.62
		caller.rotation_degrees.y = -100.0
		tully.rotation_degrees.y = 60.0)
	shot(nothing, Vector3(1.5, 1.45, -5.3), Vector3(-1.35, 1.2, -1.95), {to = Vector3(0.95, 1.5, -5.5), ride = _lift, fov = 37.0, fov_to = 34.0, ease = 1.0})
	act(nothing, func() -> void:
		_sink(-40.4, 0.7)
		tully.rotation_degrees.y = -12.0)
	act(after(&"lift_04", -0.9), caller.look.bind(Vector3(-4.0, 3.0, -8.0)))
	act(after(&"lift_04", 0.05), tully.play.bind(&"idle_look", 0.5))
	# All of them.
	var rig := Node3D.new()
	add_child(rig)
	var glow := lamp(Vector3.ZERO, Color("cfe0ea"), 0.0, 17.0, rig)
	var deep := light(all, finish_time() + 1.0, Vector3(0, -30.5, -3.5), Color("9fc0d8"), 2.4, 15.0)
	deep.omni_attenuation = 0.8
	shot(all, Vector3.ZERO, Vector3(0, 0, -8), {ride = rig, fov = 34.0, fov_to = 62.0, ease = -1.6})
	act(all - 0.05, _rise.bind(rig, 0.0))
	act(all, func() -> void:
		_sink(-37.4, 0.62)
		for p in people:
			if p is CoopExtra:
				(p as CoopExtra).look(Vector3(5.0, 3.6, -14.0))
		create_tween().tween_method(func(k: float) -> void: _rise(rig, k), 0.0, 1.0, finish_time() - all)
		var up := create_tween()
		up.tween_interval(1.2)
		up.tween_property(glow, "light_energy", 2.2, 1.5)
		create_tween().tween_property(_bulb, "scale", Vector3.ONE * 4.0, 6.0))
	sound(all + 1.4, &"metal_groan", Vector3(0, -30, 0), -4.0)
	fade(finish_time() - 1.5, 1.4, 3.0, 0.1)

func _process(delta: float) -> void:
	_y -= _speed * delta
	_lift.position.y = _y
	_player.global_position = Vector3(1.0, _y + 0.05, 1.0)
	_player.velocity = Vector3.ZERO
	super(delta)

func _sink(y: float, speed: float) -> void:
	_y = y
	_speed = speed
	_lift.position.y = y

## From over the hole up through all of them, with the lift in the middle of the picture. `k` from 0 to 1.
func _rise(rig: Node3D, k: float) -> void:
	k = clampf(ease(minf(k * 1.12, 1.0), -1.75), 0.0, 1.0)
	var way := Curve3D.new()
	way.add_point(Vector3(1.9, -29.3, -6.4), Vector3.ZERO, Vector3(0.3, 1.8, -0.9))
	way.add_point(Vector3(3.0, -23.0, -9.8), Vector3(0.2, -3.0, 0.9), Vector3(-0.3, 4.0, -0.9))
	way.add_point(Vector3(0.9, -8.0, -12.0), Vector3(0.7, -5.0, 0.4), Vector3(-0.7, 6.0, -0.4))
	way.add_point(Vector3(0.0, 13.5, -13.2), Vector3(0.0, -7.0, 0.1), Vector3.ZERO)
	var at := way.sample_baked(k * way.get_baked_length(), true)
	var look := Vector3(-1.35, _y + 1.2, -1.9).lerp(Vector3(0.0, -40.0, 0.6), smoothstep(0.0, 0.35, k))
	rig.global_transform = Transform3D(Basis.IDENTITY, at).looking_at(look, Vector3(0, 0.25, 1).normalized())

## The left hand on the rail: the lift's rail runs 1.05 m up and 0.08 inside its edge.
func _on_rail(who: CoopExtra) -> void:
	var rail := _lift.to_global(Vector3(_hold, 1.13, -WorkingsLift.HALF + 0.12))
	who.suit.reach(&"arm", 0, who.to_local(rail), Vector3(-0.8, -0.4, 0.4))

func _hang_lamp() -> void:
	var cage := MeshInstance3D.new()
	cage.mesh = load("res://world/kit/lamp_caged.res")
	_lift.add_child(cage)
	cage.position = Vector3(0.6, 3.06, 0)
	RestPaint.hold(cage)
	var work := lamp(Vector3(0.6, 2.74, 0), Color("ffd2a0"), 3.2, 15.0, _lift, true)
	work.omni_attenuation = 0.8
	_bulb = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.09
	_bulb.mesh = ball
	_bulb.material_override = Fx._glow(Color("ffd9a8"), 9.0)
	_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lift.add_child(_bulb)
	_bulb.position = Vector3(0.6, 2.8, 0)
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_loops.append_array([cage, work, _bulb])

func _settle() -> void:
	# Left hanging in the dark just short of the bottom: once it stops, the level takes anybody down there for fallen.
	_lift.set_physics_process(true)
	_lift.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_sink(-57.0, 0.0)
	_lift.speed = 0.0
	_lift.reset_physics_interpolation()
	_player.place(Transform3D(Basis(Vector3.UP, 0.6), Vector3(1.0, -56.95, 1.0)))
