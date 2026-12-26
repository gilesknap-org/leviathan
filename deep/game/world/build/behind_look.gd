extends Node
# The work of behind.gd, in a script of its own because it needs the autoloads.

const FAR := 60.0
## Every face is there twice: the way it is drawn, and turned round, which is what has no surface. A ray meets a face from its front only.
const SEEN := 1 << 18
const UNSEEN := 1 << 19
## A ray that meets an unseen side this near is the eye's own fault: it stands in something.
const NEAR := 0.12
const ALL_ROUND := 0.35

var _space: RID
var _names := {}
var _shapes := {}
var _bodies := {}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var two := "two" in args
	var stand: Array[AABB] = []
	var air: Array[AABB] = []
	var rays := 500
	for a in args:
		var kv := a.split("=")
		if kv.size() == 2 and kv[0] == "rays":
			rays = int(kv[1])
		elif kv.size() == 2:
			var n := kv[1].split_floats(",")
			var box := AABB(Vector3(n[0], n[1], n[2]), Vector3(n[3] - n[0], n[4] - n[1], n[5] - n[2])).abs()
			(stand if kv[0] == "box" else air).append(box)
	SaveFile.path = "user://behind_%d.json" % OS.get_process_id()
	Coop.active = two
	Coop.paired = two
	var level: Node3D = await Afloat.open(StringName(args[0]), get_tree())
	_space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_space, true)
	var reach := AABB()
	for box in stand + air:
		reach = box if reach.size == Vector3.ZERO else reach.merge(box)
	_collect(level, reach.grow(FAR))
	# A sheet with one side, to know that this sees what it is meant to see
	var sheet := PlaneMesh.new()
	_body("sheet", sheet, 0, null, Transform3D(Basis.IDENTITY, Vector3(0, 900, 0)))
	for body: RID in _bodies.values():
		PhysicsServer3D.body_set_space(body, _space)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var above := _look(Vector3(0, 901, 0), Vector3.DOWN)
	var below := _look(Vector3(0, 899, 0), Vector3.UP)
	if above.get("back", true) or not below.get("back", false):
		print("FAIL behind: it does not tell a front from a back: %s %s" % [above, below])
		get_tree().quit(1)
		return
	var ways := PackedVector3Array()
	for i in rays:
		var y := 1.0 - 2.0 * (i + 0.5) / rays
		ways.append(Vector3(cos(i * 2.399963) * sqrt(1.0 - y * y), y, sin(i * 2.399963) * sqrt(1.0 - y * y)))
	var eyes := _standing(level, stand)
	var standing := eyes.size()
	for box in air:
		var n := (box.size / 1.0).ceil()
		for x in int(n.x) + 1:
			for y in int(n.y) + 1:
				for z in int(n.z) + 1:
					eyes.append(box.position + box.size * Vector3(x / n.x, y / n.y, z / n.z))
	# The walking map runs a little into things, and an eye is in a head
	var head := PhysicsShapeQueryParameters3D.new()
	head.shape = SphereShape3D.new()
	(head.shape as SphereShape3D).radius = 0.22
	head.collision_mask = 1
	var solid := level.get_world_3d().direct_space_state
	var found := {}
	var inside := 0
	var clear := 0
	for i in eyes.size():
		var here := []
		head.transform.origin = eyes[i]
		var shut := not solid.intersect_shape(head, 1).is_empty()
		for way in ways:
			if shut:
				break
			var hit := _look(eyes[i], way)
			if not hit or not hit.back:
				continue
			if hit.far < NEAR:
				shut = true
				break
			here.append(hit)
		if shut or here.size() > ALL_ROUND * rays:
			inside += 1
			continue
		clear += 1
		for hit: Dictionary in here:
			var row: Dictionary = found.get_or_add(hit.name, {rays = 0, eyes = {}, best = INF, from = Vector3.ZERO, at = Vector3.ZERO})
			row.rays += 1
			row.eyes[i] = true
			if hit.far < row.best:
				row.best = hit.far
				row.from = eyes[i]
				row.at = hit.at
	var names := found.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return found[a].rays > found[b].rays)
	for n: String in names:
		var r: Dictionary = found[n]
		print("BEHIND %5d rays %4d places  %-60s nearest %.1f m, at %s from %s" % [r.rays, r.eyes.size(), n, r.best, r.at.snapped(Vector3.ONE * 0.1), r.from.snapped(Vector3.ONE * 0.1)])
	print("BEHIND %s for %s: %d standing and %d hanging places, %d of them in the open, %d things seen from behind" % [args[0], "two" if two else "one", standing, eyes.size() - standing, clear, names.size()])
	get_tree().quit()

func _look(from: Vector3, way: Vector3) -> Dictionary:
	var state := PhysicsServer3D.space_get_direct_state(_space)
	var seen := state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * FAR, SEEN))
	var near: float = from.distance_to(seen.position) if seen else FAR
	var unseen := state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * near, UNSEEN))
	if unseen and from.distance_to(unseen.position) < near - 0.004:
		return {back = true, far = from.distance_to(unseen.position), at = unseen.position, name = _names.get(unseen.rid, "?")}
	return {back = false, far = near, at = seen.position, name = _names.get(seen.rid, "?")} if seen else {}

func _standing(level: Node, boxes: Array[AABB]) -> PackedVector3Array:
	var cells := {}
	for region: NavigationRegion3D in level.find_children("*", "NavigationRegion3D", true, false):
		var nm := region.navigation_mesh
		if not nm:
			continue
		var v := nm.get_vertices()
		for p in nm.get_polygon_count():
			var q := nm.get_polygon(p)
			for k in range(1, q.size() - 1):
				# Many a floor is one great triangle
				for u in 9:
					for w in 9 - u:
						var at := region.global_transform * (v[q[0]] + (v[q[k]] - v[q[0]]) * (u / 8.0) + (v[q[k + 1]] - v[q[0]]) * (w / 8.0))
						if boxes.any(func(b: AABB) -> bool: return b.has_point(at)):
							cells[Vector3i((at / 0.8).floor())] = at
	var out := PackedVector3Array()
	for at: Vector3 in cells.values():
		out.append(at + Vector3.UP * 1.65)
		out.append(at + Vector3.UP * 1.0)
	return out

# ---- what there is to see ----------------------------------------------

func _collect(node: Node, reach: AABB) -> void:
	if node is Node3D and not (node as Node3D).visible or node is CanvasLayer or node is GPUParticles3D or node is Player or node is Enemy or node is SubViewport:
		return
	if node is MultiMeshInstance3D:
		_multi(node, reach)
	elif node is MeshInstance3D and (node as MeshInstance3D).mesh and not node.is_in_group(&"water"):
		var m := node as MeshInstance3D
		if reach.intersects(m.global_transform * m.get_aabb()) and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			for s in m.mesh.get_surface_count():
				_body(String(get_tree().root.get_path_to(m)).trim_prefix("L1Station/") + ":" + m.mesh.resource_path.get_file(), m.mesh, s, m.get_active_material(s), m.global_transform)
	for c in node.get_children():
		_collect(c, reach)

func _multi(node: MultiMeshInstance3D, reach: AABB) -> void:
	var mm := node.multimesh
	if not mm or not mm.mesh:
		return
	var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	var wide := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var b := mm.buffer
	if b.size() < n * wide:
		return
	for i in n:
		var k := i * wide
		var xf := node.global_transform * Transform3D(Vector3(b[k], b[k + 4], b[k + 8]), Vector3(b[k + 1], b[k + 5], b[k + 9]), Vector3(b[k + 2], b[k + 6], b[k + 10]), Vector3(b[k + 3], b[k + 7], b[k + 11]))
		if absf(xf.basis.determinant()) < 1e-9 or not reach.intersects(xf * mm.mesh.get_aabb()):
			continue
		for s in mm.mesh.get_surface_count():
			_body("%s:%s" % [node.name, mm.mesh.resource_path.get_file()], mm.mesh, s, node.material_override if node.material_override else mm.mesh.surface_get_material(s), xf)

## 0 cannot be seen as a surface, 1 has a front only, 2 has both, 3 is seen from behind only.
func _sides(mat: Material) -> int:
	if mat is BaseMaterial3D:
		var m := mat as BaseMaterial3D
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return 0
		return [1, 3, 2][m.cull_mode]
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		var code := (mat as ShaderMaterial).shader.code
		if "blend_add" in code or "blend_mul" in code or RegEx.create_from_string("\\bALPHA\\b").search(code):
			return 0
		return 2 if "cull_disabled" in code else 3 if "cull_front" in code else 1
	return 1

func _body(title: String, mesh: Mesh, surface: int, mat: Material, xf: Transform3D) -> void:
	var sides := _sides(mat)
	if sides == 0 or mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
		return
	var turned := xf.basis.determinant() < 0.0
	var key := [mesh.get_instance_id(), surface, sides, xf.basis.get_scale().snappedf(0.001), turned]
	var scale := xf.basis.get_scale().abs()
	var turn := xf.basis.orthonormalized()
	if turned:
		turn = Basis(-turn.x, turn.y, turn.z).orthonormalized()
	if not _shapes.has(key):
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
		# In the body's own space, so that nothing has to be stretched there
		var own := turn.inverse() * xf.basis
		var front := PackedVector3Array()
		var back := PackedVector3Array()
		for t in range(0, index.size() - 2, 3):
			var a := own * points[index[t]]
			var b := own * points[index[t + 1]]
			var c := own * points[index[t + 2]]
			if (b - a).cross(c - a).length_squared() < 1e-14:
				continue
			front.append_array([a, b, c])
			back.append_array([a, c, b])
		# The renderer turns a mirrored thing the right way round again
		if (sides == 3) != turned:
			var other := front
			front = back
			back = other
		if sides == 2:
			front.append_array(back)
			back = PackedVector3Array()
		_shapes[key] = [_shape(front), _shape(back)]
	for i in 2:
		if (_shapes[key][i] as RID).is_valid():
			PhysicsServer3D.body_add_shape(_of(title, i), _shapes[key][i], Transform3D(turn, xf.origin))

func _shape(faces: PackedVector3Array) -> RID:
	if faces.is_empty():
		return RID()
	var shape := PhysicsServer3D.concave_polygon_shape_create()
	PhysicsServer3D.shape_set_data(shape, {faces = faces, backface_collision = false})
	return shape

## One body for all of a name: there may be ten thousand bodies and no more.
func _of(title: String, side: int) -> RID:
	var key := [title, side]
	if not _bodies.has(key):
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_layer(body, UNSEEN if side else SEEN)
		PhysicsServer3D.body_set_collision_mask(body, 0)
		_bodies[key] = body
		_names[body] = title
	return _bodies[key]
