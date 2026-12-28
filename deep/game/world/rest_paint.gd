class_name RestPaint
# Paint, dirt and grain are laid over things by where they stand in the world (station, kit and rock.gdshader), so that no two are alike.
# What moves would slide through its own pattern: hold() lets it keep the piece it stands in now. No material is made for it.

static func hold(top: Node3D) -> void:
	var all := top.find_children("*", "GeometryInstance3D", true, false)
	if top is GeometryInstance3D:
		all.append(top)
	for g: GeometryInstance3D in all:
		if g is Label3D or g.get_instance_shader_parameter(&"rest_turn") != null:
			continue
		var at := g.global_transform
		var q := at.basis.get_rotation_quaternion()
		g.set_instance_shader_parameter(&"rest_turn", Vector4(q.x, q.y, q.z, q.w))
		g.set_instance_shader_parameter(&"rest_at", at.origin)

## Every body that travels: doors, lifts, gates, rafts, carriages.
static func hold_bodies(top: Node) -> void:
	for body: AnimatableBody3D in top.find_children("*", "AnimatableBody3D", true, false):
		hold(body)
