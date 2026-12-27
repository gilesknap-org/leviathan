extends "res://cutscenes/own_eyes.gd"
# Daylight. Nothing but sky, for longer than is comfortable; then Tully leans into it. Marlow sits up; and the camera does
# what Marlow's chest does: it lets go. The sun stands low, 20 degrees south of east (+x); the smoke and the way on lie north.

## Where Marlow's head lies, and the way the feet point: at the sun, near enough.
const AT := Vector2(100.0, 61.0)
const EAST := Vector3(0.93, 0, 0.37)
## Off to Marlow's right.
const SOUTH := Vector3(-0.37, 0, 0.93)
## An ankle over the sole of a boot.
const ANKLE := 0.11
## The seat that the clip `sit` thinks it has under it.
const SEAT := 0.46

## How far Marlow still leans back on both hands: 1 just come up from the sand, 0 arms on the knees.
var _lean := 1.0

func _direct() -> void:
	pauses = {&"top_01": 5.0, &"top_02": 1.1, &"top_03": 0.75, &"top_04": 4.4}
	tail = 5.2
	var here := _floor(AT.x, AT.y)
	# Sitting where Marlow lay, the hips a body's length nearer the sea. Tully comes to stand at the shoulder.
	var seat := _under(here + EAST * 0.75)
	var by := _under(seat + SOUTH * 0.74 + EAST * 0.16)
	var facing := toward(Vector3.ZERO, EAST)
	var two := both(seat, facing, _under(seat - SOUTH * 1.02 - EAST * 0.12), facing + 9.0, &"sit")
	var marlow := two[0]
	var pal := two[1]
	marlow.rest = &"sit"
	marlow.suit.clips.play(&"sit", 0.0)
	_on_the_sand(marlow, true)
	marlow.hide()
	fade(0.0, 0.0, 0.8, 2.6)
	sound(0.5, &"gull", here + Vector3(18, 12, 4))
	sound(2.6, &"gull", here + Vector3(-8, 16, -10), -4.0)
	# On your back.
	# Closer than is polite, while there is nobody but you to see it.
	var over := _under(here.lerp(by, 0.66))
	var tully := actor(TULLY, _under(over + Vector3(1.32, 0, 1.43)), 45.0)
	shot(0.0, here + Vector3(0, 0.3, 0), here + Vector3(1.9, 3.5, 1.2), {to = here + Vector3(-0.04, 0.32, -0.04), look_to = here + Vector3(1.42, 1.95, 1.95), fov = 66.0})
	act(2.2, func() -> void:
		tully.walk(PackedVector3Array([over]))
		# The beach falls here, and a walk keeps to the height it began at.
		create_tween().tween_property(tully, "position:y", over.y, 2.7))
	act(4.75, tully.settle_into.bind(&"sad", 0.6))
	act(on(&"top_01", 0.05), tully.play.bind(&"sad"))
	if pal:
		pal.lit(false)
		pal.hide()
		_on_the_sand(pal, false)
	# Sitting up, with the sun on that helmet for the first time in a day and a night.
	var up := on(&"top_02", -0.7)
	var face := seat + Vector3.UP * 0.98
	shot(up, face + EAST * 2.75 + SOUTH * 0.78 + Vector3.DOWN * 0.3, face + SOUTH * 0.3 + Vector3.DOWN * 0.3, {to = face + EAST * 2.45 + SOUTH * 0.62 + Vector3.DOWN * 0.18, look_to = face + SOUTH * 0.3 + Vector3.DOWN * 0.22, fov = 40.0, focus = 2.8})
	act(up, func() -> void:
		marlow.show()
		marlow.look(by + Vector3.UP * 0.95)
		tully.position = by
		tully.rotation_degrees.y = toward(by, seat)
		tully.settle_into(&"idle", 0.0)
		if pal:
			pal.show()
			pal.look(by + Vector3.UP * 0.95))
	act(up + 0.1, func() -> void: create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(self, "_lean", 0.0, 1.5))
	sound(up + 0.15, &"step_sand", seat, -8.0)
	sound(up + 1.3, &"step_sand", seat, -12.0)
	# Tully has thought about it.
	var reply := on(&"top_03", -0.3)
	shot(reply, face - EAST * 1.4 - SOUTH * 0.3 + Vector3.UP * 0.24, face.lerp(by + Vector3.UP * 0.93, 0.66), {to = face - EAST * 1.3 - SOUTH * 0.42 + Vector3.UP * 0.2, fov = 40.0, fov_to = 37.0, focus = 1.8})
	# The first sky for a day and a night.
	var wide := on(&"top_04", -3.2)
	shot(wide, face - EAST * 2.0 - SOUTH * 0.15 + Vector3.UP * 0.18, face + EAST * 12.0 + SOUTH * 0.6 + Vector3.UP * 0.3, {to = Vector3(89.5, 1.75, 60.2), look_to = Vector3(139, 0.6, 76), fov = 50.0, fov_to = 60.0, ease = -1.7})
	act(wide, func() -> void:
		tully.rotation_degrees.y = -112.0
		tully.settle_into(&"idle", 0.0)
		marlow.look(seat + EAST * 40.0 + Vector3.UP * 7.0)
		if pal:
			pal.look(seat + EAST * 40.0 + Vector3.UP * 7.0))
	act(on(&"top_04", 0.9), marlow.look.bind(seat + EAST * 14.0 + Vector3.UP * 11.0))
	sound(on(&"top_04", -2.4), &"gull", here + Vector3(20, 10, 0))
	# On your feet, and from the sun round to the smoke.
	var low := face + EAST * 0.25
	into_eyes(after(&"top_04", 0.9), low, low + Vector3(19, 4.2, 1.6), Transform3D(Basis(Vector3.UP, deg_to_rad(-12.0)), seat), {fov = 60.0, ease = -1.8})
	act(after(&"top_04", 0.9), func() -> void:
		marlow.hide()
		if pal:
			pal.hide())
	sound(after(&"top_04", 2.1), &"step_sand", seat, -4.0)
	sound(after(&"top_04", 2.8), &"step_sand", seat, -6.0)

## The clip sits on a chair. Here the chair is gone: down on the sand, the boots out in front and the knees up.
func _on_the_sand(who: CoopExtra, leans: bool) -> void:
	who.position.y -= SEAT
	who.lean = 0.0
	var suit := who.suit
	var boots: Array[Vector3] = []
	for side in 2:
		var to := who.transform * Vector3(-0.17 if side == 0 else 0.19, 0, -0.86 if side == 0 else -0.72)
		boots.append(_under(to) + Vector3.UP * ANKLE)
	suit.shaped.connect(func() -> void:
		var set_ := suit.bones.global_transform.affine_inverse() * global_transform
		var lean := _lean if leans else 0.0
		if lean > 0.0:
			suit.turn("spine", Basis(Vector3.RIGHT, 0.52 * lean))
			suit.turn("neck", Basis(Vector3.RIGHT, -0.38 * lean))
		for side in 2:
			var out := side * 2.0 - 1.0
			suit.reach(&"leg", side, set_ * boots[side], Vector3(0.12 * out, 1.0, -0.5))
			suit.keep_foot(side, Basis(Vector3.UP, -0.14 * out) * suit.rest("foot_r" if side else "foot_l").basis)
			if lean > 0.0:
				# Both hands flat on the sand behind, the fingers outwards.
				var on_it := smoothstep(0.0, 0.75, lean)
				var hand := "hand_r" if side else "hand_l"
				suit.reach(&"arm", side, Vector3(0.36 * out, SEAT + 0.09, 0.4), Vector3(0.5 * out, 0.3, 1.0), on_it)
				var was := suit.at(hand).basis.orthonormalized()
				var flat := Basis(Vector3.UP, -0.6 * out) * Basis(Vector3.BACK, PI * 0.5 * out) * suit.rest(hand).basis.orthonormalized()
				suit.turn(hand, was.slerp(flat, on_it) * was.inverse()))

func _under(at: Vector3) -> Vector3:
	return _floor(at.x, at.z)

func _floor(x: float, z: float) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 12, z), Vector3(x, -9, z), Layers.WORLD))
	return hit.position if hit else Vector3(x, -1.37, z)
