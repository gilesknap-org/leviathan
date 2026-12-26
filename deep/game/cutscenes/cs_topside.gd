extends Staging
# Daylight. Nothing but sky, for longer than is comfortable; then Tully leans into it. Afterwards the camera does what
# Marlow's chest does: it lets go. The sun stands low, 20 degrees south of east (+x); the smoke and the way on lie north.

const AT := Vector2(100.0, 61.0)

func _direct() -> void:
	pauses = {&"top_01": 5.0, &"top_02": 1.1, &"top_04": 4.6}
	tail = 5.2
	var here := _floor(AT.x, AT.y)
	var by := _floor(100.48, 61.52)
	fade(0.0, 0.0, 0.8, 2.6)
	sound(0.5, &"gull", here + Vector3(18, 12, 4))
	sound(2.6, &"gull", here + Vector3(-8, 16, -10), -4.0)
	# On your back.
	var tully := actor(TULLY, _floor(101.8, 62.95), 45.0)
	shot(0.0, here + Vector3(0, 0.3, 0), here + Vector3(1.9, 3.5, 1.2), {to = here + Vector3(-0.04, 0.32, -0.04), look_to = here + Vector3(1.7, 1.65, 1.6), fov = 66.0})
	act(2.2, tully.walk.bind(PackedVector3Array([by])))
	act(4.75, tully.settle_into.bind(&"sad", 0.6))
	act(on(&"top_01", 0.05), tully.play.bind(&"sad"))
	var pal := other(_floor(101.3, 59.9), -105.0, &"crouch")
	if pal:
		pal.lit(false)
		pal.look(here + Vector3(39, 9.0, 11))
		act(on(&"top_04", 1.0), func() -> void:
			pal.rest = &"idle"
			pal.play(&"idle"))
	# Sitting up.
	shot(on(&"top_02", -0.6), here + Vector3(-0.75, 0.75, -0.55), by + Vector3(0.1, 0.92, 0.1), {to = here + Vector3(-0.6, 0.86, -0.45), fov = 42.0})
	act(on(&"top_02", -0.6), tully.settle_into.bind(&"idle", 0.0))
	# The first sky for a day and a night.
	var out := _floor(102.6, 62.7)
	shot(on(&"top_04", -3.6), out + Vector3(-1.9, 0.95, -0.9), out + Vector3(12, 3.0, 5.2), {to = Vector3(89.5, 1.75, 61.0), look_to = Vector3(139, 4.8, 75), fov = 50.0, fov_to = 66.0, ease = -1.7})
	act(on(&"top_04", -3.6), func() -> void:
		tully.position = out
		tully.rotation_degrees.y = -112.0
		tully.settle_into(&"idle", 0.0))
	sound(on(&"top_04", -2.4), &"gull", here + Vector3(20, 10, 0))
	# From the sun round to the smoke.
	player_after = Transform3D(Basis(Vector3.UP, deg_to_rad(-12.0)), here)
	var eyes := here + Vector3.UP * 1.85
	shot(after(&"top_04", 0.9), eyes, eyes + Vector3(19, 4.5, 1.0), {look_to = eyes + Vector3(4.16, 0, -19.56), fov = 63.0, ease = -1.8})

func _floor(x: float, z: float) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 12, z), Vector3(x, -9, z), Layers.WORLD))
	return hit.position if hit else Vector3(x, -1.37, z)
