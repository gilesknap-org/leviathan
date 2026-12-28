extends Staging
# The first people alive, in the order you would meet them: a pair of eyes, a ladle, a face; then somebody too tall for the
# lamps, and somebody too short for his desk. Nobody makes a speech. By the end there is a mug of tea in your hand.
# The landing is cold and lies at +Z of the door (z = 10.1); the warm room is at -Z. Everyone here is the level's own
# Survivor, so whatever model they have is the one that plays.

const WARM_ONLY := 1 << 16		# of the layers a picture is made of
const ReachingArm := preload("res://people/reaching_arm.gd")
const ARMS := "res://models/gear/fp_arms.glb"
const DOOR := Vector3(3.0, 0, 10.1)
## The hatch's height above the floor.
const HATCH := 1.62
const EYES := Vector3(3.0, 1.85, 8.9)
## Her fist with the ladle: out of sight below the hatch, before it, with the bowl outside, and the bowl let down.
const DOWN := Transform3D(Vector3(0, -0.3, 0.954), Vector3(0, -0.954, -0.3), Vector3(1, 0, 0), Vector3(2.88, 1.14, 9.8))
const READY := Transform3D(Vector3(0, -0.97, 0.243), Vector3(0, -0.243, -0.97), Vector3(1, 0, 0), Vector3(2.9, 1.5, 9.8))
const OUT := Transform3D(Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(2.91, 1.565, 9.99))
const SUNK := Transform3D(Vector3(0, -0.978, -0.208), Vector3(0, 0.208, -0.978), Vector3(1, 0, 0), Vector3(2.91, 1.565, 9.96))
## Where Kit ends up, which way that is, and what hangs there.
const KEEN := Vector3(12.59, 0.6, 4.86)
const LAMP := Vector3(12.48, 3.1, 4.91)

var _door: KettleDoor
var _olwen: Survivor
var _kit: Survivor
var _lamb: Survivor
var _lamb_does := "work"
var _arm: ReachingArm
var _form: LongForm
var _shade: Pendant
var _shade_home: Transform3D
var _arms: Node3D

func _direct() -> void:
	pauses = {&"ket_01": 3.0, &"ket_02": 1.2, &"ket_03": 3.3, &"ket_04": 8.0, &"ket_05": 0.5, &"ket_06": 1.0}
	tail = 5.3
	player_after = Transform3D(Basis.IDENTITY, Vector3(EYES.x, 0, EYES.z))
	_door = Game.level.find_child("FrontDoor", true, false)
	_olwen = People.find(get_tree(), &"olwen")
	_kit = People.find(get_tree(), &"kit")
	_lamb = People.find(get_tree(), &"lamb")
	_door.load_state(false)
	_door._glow.hide()	# it stands behind whoever looks out, and burns their ears white
	# The other one knocks too, and is let in behind.
	var pal := other(Vector3(2.2, 0, 11.6), 0.0)
	if pal:
		pal.look(DOOR + Vector3(0, HATCH, 0))
	lamp(Vector3(3.2, 1.72, 11.0), Color("ffd2a0"), 0.8, 1.6)
	lamp(Vector3(3.5, 1.95, 9.75), Color("ffc890"), 0.55, 2.2)
	lamp(Vector3(11.2, 1.85, 5.7), Color("ffc890"), 0.5, 2.6)
	lamp(Vector3(6.3, 1.75, 7.2), Color("ffc890"), 0.6, 2.6)
	Game.level._power()	# the lights the room will have when it is yours
	# But the cold from the landing not before one looks in, or it stands on the shut door as a disc; and never on Olwen, whom it bleaches
	WorldFx.current.set_power("kettle_cold", false)
	for lamp_: LightFixture in get_tree().get_nodes_in_group(&"circuit_kettle_cold"):
		lamp_.light.light_cull_mask &= ~WARM_ONLY
	_put_on(_olwen, WARM_ONLY)
	_form = LongForm.new()
	add_child(_form)
	_form.position = Vector3(7.86, 0, 8.02)
	_lamb.position.y = _lamb.home.y - 1.34
	_lamb_does = _lamb.pastime
	_lamb.pastime = "listen"
	_olwen.pastime = "idle"
	_stand(_olwen, Vector3(DOOR.x + 0.08, 0.09, DOOR.z - 0.36))
	_olwen._gesture = 1000.0	# no arms through the steel
	_olwen.body.play(&"idle")
	_look_here(DOOR + Vector3(0, 0, 1.5))
	# Her own ladle in her own fist, which stays behind the steel: only the ladle comes out.
	_arm = ReachingArm.on(_olwen.body)
	_arm.carry = "ladle"
	_arm.lies = Transform3D(Basis.IDENTITY, Vector3(0, -0.06, 0))
	_arm.pole = Vector3(-0.35, -1.0, -0.2)
	_arm.fist = DOWN

	fade(0.0, 0.0, 0.25, 1.1)
	# The door at the bottom of everything, and a knock.
	shot(0.0, Vector3(3.75, 1.5, 14.0), Vector3(2.95, 1.45, 10.1), {to = Vector3(3.5, 1.56, 12.9), fov = 50.0, ease = 1.0})
	for i in 3:
		sound(1.15 + i * 0.27, &"distant_knock", DOOR + Vector3(0, 1.3, 0.1), 2.0)
	# Eyes; and then the ladle.
	shot(on(&"ket_01", -0.75), Vector3(3.16, 1.66, 11.45), Vector3(3.02, HATCH - 0.01, 10.1), {to = Vector3(3.13, 1.65, 11.3), fov = 28.0})
	act(on(&"ket_01", -0.55), _door.open_hatch)
	act(on(&"ket_01", 0.95), _ladle.bind(READY, 0.4))
	act(on(&"ket_01", 1.35), _ladle.bind(OUT, 0.26, Tween.TRANS_BACK, Tween.EASE_OUT))
	act(on(&"ket_02", -0.55), _ladle.bind(OUT.translated(Vector3(0, 0.01, -0.09)), 0.22))
	act(on(&"ket_02", -0.3), _ladle.bind(OUT.translated(Vector3(0, 0.015, 0.01)), 0.2, Tween.TRANS_BACK, Tween.EASE_OUT))
	# Not one of them, then.
	act(after(&"ket_02", 0.35), _ladle.bind(SUNK, 0.4))
	act(after(&"ket_02", 0.85), _ladle.bind(READY, 0.3))
	act(after(&"ket_02", 1.15), _ladle.bind(DOWN, 0.35))
	act(after(&"ket_02", 1.45), _door.close_hatch)
	act(after(&"ket_02", 1.9), _to_the_door)
	sound(after(&"ket_02", 1.95), &"door_locked", DOOR + Vector3.UP, -4.0)
	# The door, and who was behind it.
	shot(after(&"ket_02", 2.2), Vector3(3.05, 1.6, 12.7), Vector3(3.0, 1.4, 9.2), {to = Vector3(3.02, 1.6, 10.7), look_to = Vector3(3.0, 1.46, 8.6), fov = 48.0, fov_to = 34.0, ease = -1.5})
	act(after(&"ket_02", 2.35), _door.open)
	act(after(&"ket_03", 0.75), func() -> void: _olwen.stroll(PackedVector3Array([Vector3(1.7, 0, 7.5), Vector3(1.35, 0, 6.6), Vector3(1.35, 0, 2.0)]), false, 1.02))
	# The best place in the world.
	act(after(&"ket_03", 0.65), func() -> void: WorldFx.current.set_power("kettle_cold", true))
	shot(after(&"ket_03", 1.0), Vector3(2.8, 1.7, 9.75), Vector3(4.9, 1.3, 1.5), {to = Vector3(2.95, 1.66, 8.6), look_to = Vector3(5.3, 1.3, 1.2), fov = 68.0, fov_to = 62.0})
	# Somebody is very pleased to see you, and too tall to show it safely.
	var kit := after(&"ket_03", 3.7)
	shot(kit, Vector3(10.45, 1.95, 5.75), Vector3(12.8, 2.12, 4.62), {to = Vector3(10.6, 1.97, 5.7), fov = 46.0})
	act(kit, _hang_low)
	act(kit + 0.25, func() -> void: _kit.create_tween().set_trans(Tween.TRANS_SINE).tween_property(_kit, "_home", _facing(KEEN - _kit.home), 0.4))
	act(kit + 0.6, func() -> void: _kit.stroll(PackedVector3Array([KEEN])))
	act(kit + 0.86, _bonk)
	act(kit + 1.75, func() -> void:
		_kit.calm()
		_kit.wave())
	# Welfare. Nobody is there; then he is.
	var desk := kit + 3.05
	act(desk, _look_here.bind(Vector3(6.2, 0, 6.0), _lamb, 0.0))
	shot(desk, Vector3(6.35, 1.42, 6.2), Vector3(7.3, 1.12, 8.8), {to = Vector3(6.6, 1.42, 6.55), look_to = _lamb.home + Vector3(0, 1.3, 0), fov = 38.0})
	for i in 2:
		act(desk + 0.35 + i * 0.5, func() -> void: HouseSound.play(&"desk_bell", Game.level.find_child("DeskBell", true, false)))
	act(desk + 1.2, func() -> void: _lamb.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_lamb, "position:y", _lamb.home.y, 0.5))
	shot(on(&"ket_05", -0.1), Vector3(6.95, 1.42, 7.0), _lamb.home + Vector3(0, 1.4, 0), {to = Vector3(7.0, 1.42, 7.1), fov = 30.0, focus = 1.9})
	# The long one.
	shot(on(&"ket_06", 0.5), Vector3(7.7, 0.3, 4.62), Vector3(7.62, 0.72, 8.3), {to = Vector3(7.74, 0.24, 4.5), look_to = Vector3(7.7, 0.42, 7.4), fov = 50.0})
	act(on(&"ket_06", 0.5), _look_here.bind(Vector3(EYES.x, 0, EYES.z), _lamb, 0.0))
	act(on(&"ket_06", 0.75), _form.unroll.bind(2.9))
	sound(on(&"ket_06", 0.75), &"pickup", Vector3(7.86, 0.8, 7.7), -8.0)
	# And tea.
	shot(after(&"ket_06", 2.0), EYES, EYES + Vector3(0.0, -0.5, -5.0), {look_to = EYES + Vector3(0, 0, -5.0), fov = 63.0, ease = -2.0})
	act(after(&"ket_06", 2.0), _tea)
	if pal:
		act(after(&"ket_06", 2.0), func() -> void:
			pal.position = Vector3(4.3, 0, 6.3)
			pal.rotation_degrees.y = 62.0
			pal.look(_olwen)
			# In from the cold: that light reaches the legs through the open door and stops at the belt
			_put_on(pal, WARM_ONLY)
			lamp(Vector3(3.5, 1.9, 7.3), Color("ffc890"), 0.5, 2.4))
	act(after(&"ket_06", tail - 0.7), func() -> void: _arms.create_tween().set_trans(Tween.TRANS_SINE).tween_property(_arms, "position:y", _arms.position.y - 0.45, 0.6))

func _put_on(who: Node3D, layer: int) -> void:
	for part: GeometryInstance3D in who.find_children("*", "GeometryInstance3D", true, false):
		part.layers = layer

## Everyone where the level keeps them, the door open, and the form where it fell.
func _settle() -> void:
	_door.load_state(true)
	_door._hatch.position.x = 0.0
	_door._glow.light_energy = 0.0
	_door._glow.show()
	WorldFx.current.set_power("kettle_cold", true)
	_put_on(_olwen, 1)
	_olwen.pastime = "work"
	_lamb.pastime = _lamb_does
	for who: Survivor in [_olwen, _kit, _lamb]:
		if who.startled:
			who.calm()
		_stand(who, who.home)
		who._gesture = 0.0
	if _shade:
		_shade.transform = _shade_home
	_arm.queue_free()
	_form.lie()
	_form.reparent(Game.level)

# ---- Olwen -------------------------------------------------------------

func _to_the_door() -> void:
	_olwen._gesture = 0.0
	_stand(_olwen, Vector3(3.0, 0, 8.6))
	_look_here(DOOR + Vector3(0, 0, 2.2))	# clear of the door as it swings
	_arm.weight = 0.0

func _stand(who: Survivor, at: Vector3) -> void:
	who._route += 1
	who.strolling = false
	who.position = at
	who._home = who._spot_yaw
	who._turned = 0.0
	who.rotation.y = who._home
	if who._gesture <= 0.0:
		who._play(StringName(who.pastime))
		who.body.settle()

## They look at the player, wherever the camera is; so the player stands where the camera is.
func _look_here(at: Vector3, who := _olwen, facing := PI) -> void:
	for p: Player in get_tree().get_nodes_in_group(&"player"):
		p.place(Transform3D(Basis(Vector3.UP, facing), at))	# back turned: their lamp would bleach a face
	who._glancing = true
	who._glance = 12.0

## The fist from where it is to another place, with the ladle in it.
func _ladle(to: Transform3D, time: float, how := Tween.TRANS_SINE, ease := Tween.EASE_IN_OUT) -> void:
	var from := Transform3D(_arm.fist.basis.orthonormalized(), _arm.fist.origin)
	var till := to.basis.orthonormalized()
	_arm.create_tween().set_trans(how).set_ease(ease).tween_method(func(t: float) -> void:
		_arm.fist = Transform3D(from.basis.slerp(till, clampf(t, 0.0, 1.0)), from.origin.lerp(to.origin, t)), 0.0, 1.0, time)

# ---- Kit ---------------------------------------------------------------

func _facing(way: Vector3) -> float:
	return atan2(-way.x, -way.z)

## The lamp from over the desk, for as long as nobody can see the desk.
func _hang_low() -> void:
	for p: Node in Game.level.find_children("*", "Pendant", true, false):
		if (p as Node3D).global_position.distance_to(Vector3(12.5, 2.78, 3.1)) < 0.4:
			_shade = p
	if not _shade:
		return
	_shade_home = _shade.transform
	_swing(0.0)

func _swing(angle: float) -> void:
	if not _shade:
		return
	var way := (KEEN - _kit.home).slide(Vector3.UP).normalized()
	var turned := Basis(Vector3.UP.cross(way), -angle)
	_shade.global_transform = Transform3D(turned, LAMP + turned * Vector3(0, -0.66, 0))

func _bonk() -> void:
	HouseSound.play(&"cup", _kit, 6.0, 0.6)
	Sfx.play(&"spanner_hit_metal", LAMP + Vector3.DOWN * 0.6, -14.0, 1.5)
	_kit.startle(LAMP + Vector3.DOWN * 0.5)
	_kit._route += 1
	_kit.strolling = false
	_kit.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(_kit, "position", _kit.home, 0.35)
	create_tween().tween_method(func(t: float) -> void: _swing(0.62 * exp(-0.5 * t) * sin(t * 3.9)), 0.0, 6.0, 6.0)

# ---- tea ---------------------------------------------------------------

func _tea() -> void:
	_look_here(Vector3(EYES.x, 0, EYES.z))
	_olwen.pastime = "work"
	_stand(_olwen, _olwen.home)
	_kit.calm()
	_stand(_kit, _kit.home)
	if _shade:
		_shade.transform = _shade_home
	_arms = prop(ARMS, EYES + Vector3(0.0, -0.45, -0.06))
	var player: AnimationPlayer = _arms.find_children("*", "AnimationPlayer", true, false)[0]
	player.play(&"use", 0.0)
	player.advance(0.294)
	player.pause()
	var bones: Skeleton3D = _arms.find_children("*", "Skeleton3D", true, false)[0]
	bones.set_bone_pose_scale(bones.find_bone("shoulder_l"), Vector3.ONE * 0.001)
	var mug: Node3D = (Game.level.find_child("Tea", true, false) as Meal)._model.duplicate()
	_arms.add_child(mug)
	mug.scale = Vector3.ONE
	mug.position = Vector3(-0.045, -0.2, -0.6)
	_arms.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(_arms, "position:y", EYES.y - 0.05, 1.1)
