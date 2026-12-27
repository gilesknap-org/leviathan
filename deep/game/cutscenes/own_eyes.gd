extends Staging
# A scene that begins and ends behind Marlow's eyes, so that play runs into it and out of it without a cut.

func marlow() -> Player:
	return (Game.level as Level).player

## Moss plays on this screen; or is to be looked at in pictures.
func i_am_moss() -> bool:
	return Coop.number(marlow()) == 1 or stand_in == 0

## The first shot: from exactly where the player is looking, away to `to`.
func out_of_eyes(to: Vector3, look_to: Vector3, options := {}) -> void:
	var eye := marlow().view.camera
	var here := eye.global_position
	options.merge({to = to, look_to = look_to, fov = eye.fov})
	shot(0.0, here, here - eye.global_basis.z * to.distance_to(look_to), options)

## The last shot: comes to rest where the player will stand, looking the way the player will look.
func into_eyes(at: float, from: Vector3, look: Vector3, after_: Transform3D, options := {}) -> void:
	player_after = after_
	if i_am_moss():
		# With two, Moss stands beside it
		after_ = CoopPeople.beside(get_world_3d().direct_space_state, after_)
	var eye := after_.origin + Vector3.UP * PlayerMotor.EYE
	options.merge({to = eye, look_to = eye - after_.basis.z * from.distance_to(look), fov_to = Settings.vertical_fov()})
	shot(at, from, look, options)

## A light that burns between two moments.
func light(at: float, until: float, where: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := lamp(where, color, energy, reach)
	l.hide()
	act(at, l.show)
	act(until, l.hide)
	return l

## The floor under a point.
func floor_at(x: float, z: float, y := 0.0) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.6, z), Vector3(x, y - 1.6, z), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if hit else Vector3(x, y, z)

## Turn to face a point, in degrees, for a model that faces -Z.
static func toward(from: Vector3, to: Vector3) -> float:
	return rad_to_deg(atan2(from.x - to.x, from.z - to.z))
