class_name InductionDress
# What the course looks like: surfaces over the plain slabs, lamps where the lights are, and the kit along the walls. Nothing
# here changes where anybody can stand except in the passages and halls between rooms, where `solid` pieces are kept to walls.

## CoopKit colours and the surfaces that take their place.
const SURFACES := {
	"565c60": "paint_cream", "474c50": "floor_plate", "3b4044": "concrete", "6a5a3c": "paint_orange", "4a5055": "steel_dark",
	"2d4a4c": "concrete", "7a4a32": "paint_red", "3d4448": "paint_teal", "8f9599": "steel",
	# What the company calls damp.
	"5a3f48": "rock_living", "5b2f3a": "rock_living", "3b2a30": "rock_wet",
}
## Walls with a painted dado, and what the dado is made of from the first stretch to the last.
const WALLS := ["565c60"]
const DADO := 1.15

static var _made := {}

static func surface(id: String) -> Material:
	if not _made.has(id):
		var m: ShaderMaterial = load("res://world/materials/%s.tres" % id).duplicate()
		if m.shader.resource_path.ends_with("station.gdshader"):
			# These boxes carry no wear of their own.
			m.set_shader_parameter(&"no_colors", true)
		_made[id] = m
	return _made[id]

static func dress(course: Induction) -> void:
	for child: Node in course.get_children():
		if child is InductionWay or child.get_script() and child.has_method("finish"):
			_skin(child as Node3D)
	for i in course.stretches.size():
		_hang_lamps(course.stretches[i].node)
		if i > 0:
			_hang_lamps(course.get_node("Way%d" % i))

# ---- surfaces ----------------------------------------------------------

static func slabs(of: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for body in of.get_children():
		if body is StaticBody3D:
			for m in body.get_children():
				if m is MeshInstance3D and m.mesh is BoxMesh and m.material_override is StandardMaterial3D:
					out.append(m)
	return out

static func _skin(part: Node3D) -> void:
	var floors: Array[float] = [0.0]
	if part.get("exit") is Vector3:
		floors.append(part.exit.y)
	for m in slabs(part):
		var colour: String = (m.material_override as StandardMaterial3D).albedo_color.to_html(false)
		if not SURFACES.has(colour):
			continue
		m.material_override = surface(SURFACES[colour])
		if colour in WALLS:
			for y in floors:
				_dado(part, m, y)

## Darker paint to hip height with a stripe over it, as in every corridor the company ever built.
static func _dado(part: Node3D, m: MeshInstance3D, y: float) -> void:
	var size: Vector3 = (m.mesh as BoxMesh).size
	var at: Vector3 = (m.get_parent() as Node3D).position
	if at.y - size.y * 0.5 > y + 0.02 or at.y + size.y * 0.5 < y + 1.8 or minf(size.x, size.z) > 1.0:
		return
	_sheet(part, Vector3(size.x + 0.02, DADO, size.z + 0.02), Vector3(at.x, y + DADO * 0.5, at.z), "tile_green")
	_sheet(part, Vector3(size.x + 0.03, 0.07, size.z + 0.03), Vector3(at.x, y + DADO + 0.035, at.z), "paint_orange")
	_sheet(part, Vector3(size.x + 0.04, 0.12, size.z + 0.04), Vector3(at.x, y + 0.06, at.z), "rubber")

static func _sheet(part: Node3D, size: Vector3, at: Vector3, material: String) -> void:
	var box := BoxMesh.new()
	box.size = size
	Build.part(part, box, surface(material), at)

# ---- light -------------------------------------------------------------

## A lamp on a rod wherever there is a light with a roof over it.
static func _hang_lamps(part: Node3D) -> void:
	var roofs: Array[AABB] = []
	for m in slabs(part):
		var size: Vector3 = (m.mesh as BoxMesh).size
		roofs.append(AABB((m.get_parent() as Node3D).position - size * 0.5, size))
	for lamp: Node in part.get_children():
		if not lamp is OmniLight3D:
			continue
		var at: Vector3 = lamp.position
		var top := INF
		for box in roofs:
			if at.x > box.position.x and at.x < box.end.x and at.z > box.position.z and at.z < box.end.z and box.position.y > at.y:
				top = minf(top, box.position.y)
		if top - at.y > 3.5:
			continue
		piece(part, "lamp_caged", at + Vector3(0, 0.24, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if top - at.y > 0.3:
			Build.part(part, Build.tube(0.012, 0.012, top - at.y - 0.22), surface("steel_dark"), Vector3(at.x, (top + at.y + 0.22) * 0.5, at.z))

# ---- pieces ------------------------------------------------------------

## A piece of the kit. Wall pieces have their backs to what they hang on and face -Z before turning.
static func piece(parent: Node3D, id: String, at: Vector3, turn := 0.0, size := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = load("res://world/kit/%s.res" % id)
	m.position = at
	m.rotation_degrees.y = turn
	m.scale = Vector3.ONE * size
	m.visibility_range_end = 70.0
	if id == "lamp_caged":
		m.set_instance_shader_parameter(&"lamp", Vector3(1.0, 0.86, 0.66))
		m.set_instance_shader_parameter(&"lit", 1.0)
	parent.add_child(m)
	return m

## The same, and nobody walks through it.
static func solid(parent: Node3D, id: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var m := piece(parent, id, at, turn)
	var box := m.mesh.get_aabb()
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = box.size
	shape.shape = form
	shape.position = box.get_center()
	body.add_child(shape)
	m.add_child(body)
	return m
