class_name InductionDress
# What the course looks like: surfaces over the plain slabs, lamps where the lights are, and the kit along the walls. Nothing
# here changes where anybody can stand except in the passages and halls between rooms, where `solid` pieces are kept to walls.

## CoopKit colours and the surfaces that take their place.
const SURFACES := {
	"565c60": "paint_cream", "474c50": "floor_plate", "3b4044": "concrete", "6a5a3c": "paint_orange", "4a5055": "steel_dark",
	"2d4a4c": "concrete", "7a4a32": "paint_red", "3d4448": "paint_grey", "8f9599": "steel",
	# What the company calls damp.
	"5a3f48": "rock_wet", "5b2f3a": "rock_wet", "3b2a30": "rock_wet",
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
			if id.begins_with("paint"):
				m.set_shader_parameter(&"streaks", 0.3)
				m.set_shader_parameter(&"grime", 0.6)
		_made[id] = m
	return _made[id]

## More light, where the rooms' own lamps leave the front of something dark.
const FILL := [["Room5", Vector3(-6, 3.2, -2.6)], ["Room5", Vector3(2.6, 3.2, -2.6)], ["Room1", Vector3(0, 0.6, -9)], ["Room3", Vector3(0, 2.3, -3.6)], ["Room3", Vector3(0, 2.3, -10)]]

static func dress(course: Induction) -> void:
	for spot: Array in FILL:
		var lamp := CoopKit.lamp(course.get_node(NodePath(spot[0])), spot[1], "ffe8c8", 9.0, 1.6)
		lamp.name = "Fill"
		lamp.light_specular = 0.2
	for i in course.stretches.size():
		_hang_lamps(course.stretches[i].node)
		if i > 0:
			_hang_lamps(course.get_node("Way%d" % i))
	for child: Node in course.get_children():
		if child is InductionWay or child.get_script() and child.has_method("finish"):
			_skin(child as Node3D)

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
	# People come in at 0 and leave at the height of `exit`. Bands that would run into each other are left out.
	var floors: Array[float] = [0.0]
	if part.get("exit") is Vector3 and part.exit.y != 0.0:
		if part.exit.y > 3.0:
			floors.append(part.exit.y)
		else:
			floors = [part.exit.y]
	if part.get("door") is TwoHander:
		_door(part.door)
	for m in slabs(part):
		var colour: String = (m.material_override as StandardMaterial3D).albedo_color.to_html(false)
		if not SURFACES.has(colour):
			continue
		var size := (m.mesh as BoxMesh).size
		var tall := size.y > 0.6 and minf(size.x, size.z) > 1.0
		m.material_override = surface("paint_grey" if colour == "4a5055" and tall else SURFACES[colour])
		if SURFACES[colour].begins_with("rock"):
			m.mesh = _plain(size)
		if tall and colour in ["474c50", "4a5055"]:
			_ledge(part, m, size)
		if colour in WALLS:
			for y in floors:
				_dado(part, m, y)

## The heavy doors: company yellow, with a striped band at the foot of each leaf.
static func _door(door: TwoHander) -> void:
	for leaf: Node in door.get_children():
		if not leaf is AnimatableBody3D:
			continue
		for m: Node in leaf.get_children():
			if m is MeshInstance3D:
				m.material_override = surface("paint_mustard")
		for y: float in [-1.15, 1.2]:
			Build.part(leaf, Build.block(Vector3(door.width * 0.5 - 0.06, 0.3, 0.33), 0.01), surface("paint_stripe"), Vector3(0, y, 0))
		Build.part(leaf, Build.block(Vector3(door.width * 0.5 - 0.3, 0.12, 0.36), 0.02), surface("steel"), Vector3(0, 0.1, 0))

## Rock reads its wear from vertex colour, and a box without any shows everything the rock can turn into. Damp, and no more.
static func _plain(size: Vector3) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var wear := PackedColorArray()
	wear.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	wear.fill(Color(0.45, 0, 0, 0.72))
	arrays[Mesh.ARRAY_COLOR] = wear
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

## The front of a ledge: plain grey, and a striped lip that shows where the edge is.
static func _ledge(part: Node3D, m: MeshInstance3D, size: Vector3) -> void:
	var at: Vector3 = (m.get_parent() as Node3D).position
	var top := at.y + size.y * 0.5
	_sheet(part, Vector3(size.x + 0.02, size.y - 0.01, size.z + 0.02), Vector3(at.x, at.y - 0.01, at.z), "paint_grey")
	_sheet(part, Vector3(size.x + 0.04, 0.18, size.z + 0.04), Vector3(at.x, top - 0.1, at.z), "paint_stripe")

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
		if not lamp is OmniLight3D or lamp.name.begins_with("Fill"):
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
			Build.part(part, Build.tube(0.012, 0.012, top - at.y - 0.22), surface("steel_dark"), Vector3(at.x, (top + at.y + 0.22) * 0.5, at.z)).name = "Cable"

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
	var box := Shell.outline(m.mesh)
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
