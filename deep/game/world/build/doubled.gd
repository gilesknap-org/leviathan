class_name Doubled extends Afloat
# Finds surfaces that flicker because two of them lie in the same place: drawn faces of different pieces, or of one piece, in one plane,
# facing the same way, over an area one can see. The depth buffer cannot say which is in front, so each pixel takes now one and now the other.
# Takes a level that is in the tree (Afloat.open) and looks at the triangles of its visible meshes, its written signs and its people as they stand.
# Rock, scattered small things, whoever fights, the player's own hands and what nobody can see from where a player can stand are left out.
# What a picture shows (red on white, at 1 to 100 m, at any slant): two faces in one plane flicker, 0.05 mm apart they never do.
# On its own: DOUBLED=l1_station run.sh test doubled

## Closer than this two faces may not be told apart. The buffer itself is far finer; what errs is where the corners come out.
const NEAR := 0.0004
## A patch smaller than this, in square metres, nobody notices.
const LEAST := 0.0004
## Triangles smaller than this are heads of bolts and the like.
const SPECK := 0.00002
## People are made of far smaller ones
const FINE := 0.0000002
const TURN := 24.0
## Two faces that lean against each other by less than this (a quarter of a degree) share a strip wide enough to see
const LEAN := 0.004
const CELL := 1.0

class Face:
	var a: Vector3
	var b: Vector3
	var c: Vector3
	var n: Vector3
	var d: float
	var lo: Vector3
	var hi: Vector3
	var paint: int
	var at: Vector3i

class Form:
	var faces: Array[Face] = []
	var box := AABB()
	var paints: Array = []
	## Vertex colours and texture places of each paint, for what looks the same need not be told apart
	var looks: Array = []
	var title := ""
	var own: Array = []
	## Of a large mesh, the faces by where they are: a cliff has a hundred neighbours, and each touches a corner of it
	var cells := {}
	## and those that reach over too many places to be put in each
	var wide: Array[Face] = []

	func sort_in() -> void:
		if faces.size() < 1500:
			return
		for f in faces:
			var lo := Vector3i((f.lo / CELL).floor())
			var hi := Vector3i((f.hi / CELL).floor())
			var many := hi - lo + Vector3i.ONE
			if many.x * many.y * many.z > 60:
				wide.append(f)
				continue
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						cells.get_or_add(Vector3i(x, y, z), []).append(f)

	func within(part: AABB) -> Array[Face]:
		var lo := Vector3i((part.position / CELL).floor())
		var hi := Vector3i((part.end / CELL).floor())
		var size := hi - lo + Vector3i.ONE
		if not cells or size.x * size.y * size.z > cells.size():
			return faces
		var found: Array[Face] = wide.duplicate()
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					for f: Face in cells.get(Vector3i(x, y, z), []):
						# In several cells: taken from the first of them that is looked at
						if Vector3i((f.lo / CELL).floor()).max(lo) == Vector3i(x, y, z):
							found.append(f)
		return found

class Thing:
	var name := ""
	var node: Node3D
	var slot := 0
	var form: Form
	var at: Transform3D
	var box: AABB

class Fight:
	var one: Thing
	var two: Thing
	var plane: Vector3
	var where: Vector3
	var area := 0.0
	var paints := ""
	var eye: Vector3
	var spots := PackedVector3Array()

## Also what is hidden now: what other visits, a solved puzzle or somebody's rescue will show
var every := false

var things: Array[Thing] = []
var fights: Array[Fight] = []
var unseen_fights: Array[Fight] = []
var _forms := {}
var _pairs := {}
var _eyes_by := {}
var _see_through := RegEx.create_from_string("(?m)^[^/\n]*\\bALPHA\\b\\s*[*]?=")

## Whether a paint takes its pictures by the piece's own places or from where it stands in the world
var _placed := RegEx.create_from_string("\\bUV2?\\b")

func look(top: Node) -> Array[Fight]:
	_top = top
	_own = own_rules(Game.level_id)
	var t := Time.get_ticks_msec()
	_gather(top)
	var t2 := Time.get_ticks_msec()
	var forms := _forms.values().filter(func(f: Form) -> bool: return f != null)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: forms[i].own = _compare(forms[i], forms[i], Transform3D.IDENTITY, true), forms.size())
	WorkerThreadPool.wait_for_group_task_completion(job)
	var t3 := Time.get_ticks_msec()
	_meet()
	var t4 := Time.get_ticks_msec()
	await _keep_seen(top)
	print("     %d things of %d forms; ms: gather %d, themselves %d, each other %d, seen %d; %d seen, %d not" % [things.size(), forms.size(), t2 - t, t3 - t2, t4 - t3, Time.get_ticks_msec() - t4, fights.size(), unseen_fights.size()])
	return fights

# ---- What there is ------------------------------------------------------------------------

func _gather(node: Node) -> void:
	if node is Node3D and not (node as Node3D).visible and not every:
		return
	if node is CanvasLayer or node is GPUParticles3D or node is Camera3D or node is SubViewport or node is Enemy or node is Player or node is WorldEffect:
		return
	if node is MultiMeshInstance3D:
		_gather_many(node)
	elif node is MeshInstance3D and (node as MeshInstance3D).mesh and not node.name.begins_with("Chunk_"):
		var m := node as MeshInstance3D
		if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			var bones := m.get_node_or_null(m.skeleton) as Skeleton3D if m.skeleton and m.skin else null
			_put(m, _posed(m, bones) if bones else m.mesh, m.global_transform, String(_top.get_path_to(m)))
	elif node is Label3D or node is SpriteBase3D:
		var flat := ArrayMesh.new()
		var tris: PackedVector3Array = node.generate_triangle_mesh().get_faces() if node.generate_triangle_mesh() else PackedVector3Array()
		if tris:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = tris
			flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED if node.double_sided else BaseMaterial3D.CULL_BACK
			flat.surface_set_material(0, mat)
			_put(node, flat, (node as Node3D).global_transform, String(_top.get_path_to(node)))
	for c in node.get_children():
		_gather(c)

## Somebody's mesh as they stand at this moment
static func _posed(m: MeshInstance3D, bones: Skeleton3D) -> ArrayMesh:
	var ways: Array[Transform3D] = []
	for i in m.skin.get_bind_count():
		var name := m.skin.get_bind_name(i)
		var bone := bones.find_bone(name) if name else m.skin.get_bind_bone(i)
		ways.append(bones.get_bone_global_pose(bone) * m.skin.get_bind_pose(i) if bone >= 0 else Transform3D.IDENTITY)
	var posed := ArrayMesh.new()
	for s in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_BONES] != null:
			var of: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var much: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var n := of.size() / v.size()
			for i in v.size():
				var p := Vector3.ZERO
				for k in range(i * n, i * n + n):
					if much[k] > 0.0:
						p += ways[of[k]] * v[i] * much[k]
				v[i] = p
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			b[k] = a[k]
		b[Mesh.ARRAY_VERTEX] = v
		posed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		posed.surface_set_name(s, (m.mesh as ArrayMesh).surface_get_name(s) if m.mesh is ArrayMesh else "")
		posed.surface_set_material(s, m.mesh.surface_get_material(s))
	return posed

func _gather_many(node: MultiMeshInstance3D) -> void:
	var mm := node.multimesh
	if not mm or not mm.mesh or node.name.begins_with("Scatter"):
		return
	var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	var buffer := mm.buffer
	var wide := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	if buffer.size() < n * wide:
		return
	for i in n:
		var b := buffer.slice(i * wide, i * wide + 12)
		var at := Transform3D(Vector3(b[0], b[4], b[8]), Vector3(b[1], b[5], b[9]), Vector3(b[2], b[6], b[10]), Vector3(b[3], b[7], b[11]))
		_put(node, mm.mesh, node.global_transform * at, String(node.name), i)

func _put(node: GeometryInstance3D, mesh: Mesh, at: Transform3D, title: String, slot := 0) -> void:
	if absf(at.basis.determinant()) < 1e-9:
		return
	var paints := []
	for s in mesh.get_surface_count():
		var mat := node.material_override
		if not mat and node is MeshInstance3D:
			mat = (node as MeshInstance3D).get_surface_override_material(s)
		paints.append(mat if mat else mesh.surface_get_material(s))
	var key := [mesh, paints]
	if not _forms.has(key):
		_forms[key] = _form(mesh, paints, FINE if node is MeshInstance3D and mesh != (node as MeshInstance3D).mesh else SPECK)
	var form: Form = _forms[key]
	if form.faces.is_empty():
		return
	var t := Thing.new()
	t.node = node
	t.slot = slot
	t.form = form
	t.name = title if form.title == "" or form.title in title else title + ":" + form.title
	t.at = at
	t.box = at * form.box
	things.append(t)

func _form(mesh: Mesh, paints: Array, speck: float) -> Form:
	var arrays := []
	var names := []
	for s in mesh.get_surface_count():
		var lines: bool = mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES
		arrays.append([] if lines else mesh.surface_get_arrays(s))
		names.append((mesh as ArrayMesh).surface_get_name(s) if mesh is ArrayMesh else "")
	var form := form_of(arrays, paints, names, mesh.get_aabb(), speck)
	form.sort_in()
	form.title = mesh.resource_path.get_file().get_basename() if mesh.resource_path.begins_with("res://") and not "::" in mesh.resource_path else ""
	return form

func form_of(arrays: Array, paints: Array, names: Array, box: AABB, speck := SPECK) -> Form:
	var form := Form.new()
	form.box = box
	for s in arrays.size():
		var a: Array = arrays[s]
		var how := _how(paints[s])
		if a.is_empty() or names[s] == "contact" or how.air:
			continue
		var paint := form.paints.size()
		form.paints.append({title = names[s] if names[s] else String(paints[s].resource_path.get_file().get_basename()) if paints[s] else "?", mat = paints[s], clear = how.clear, surface = s, everywhere = paints[s] is ShaderMaterial and not _placed.search((paints[s] as ShaderMaterial).shader.code)})
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var at: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		form.looks.append([a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray(), a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()])
		for t in range(0, at.size() - 2, 3):
			if how.front:
				_face(form, v, Vector3i(at[t], at[t + 1], at[t + 2]), paint, speck)
			if how.back:
				_face(form, v, Vector3i(at[t], at[t + 2], at[t + 1]), paint, speck)
	return form

func _face(form: Form, v: PackedVector3Array, at: Vector3i, paint: int, speck: float) -> void:
	var a := v[at.x]
	var b := v[at.y]
	var c := v[at.z]
	var n := (c - a).cross(b - a)
	var l := n.length()
	if l < 2.0 * speck:
		return
	var f := Face.new()
	f.a = a; f.b = b; f.c = c; f.n = n / l; f.d = f.n.dot(a); f.paint = paint; f.at = at
	f.lo = a.min(b).min(c); f.hi = a.max(b).max(c)
	form.faces.append(f)

## air: light, haze and the like; clear: can be seen through, so writes no depth; front, back: the sides it is drawn from
func _how(mat: Material) -> Dictionary:
	if mat is BaseMaterial3D:
		var m := mat as BaseMaterial3D
		var blend := m.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]
		return {air = m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or m.no_depth_test, clear = blend, front = m.cull_mode != BaseMaterial3D.CULL_FRONT, back = m.cull_mode != BaseMaterial3D.CULL_BACK}
	var code: String = (mat as ShaderMaterial).shader.code if mat is ShaderMaterial and (mat as ShaderMaterial).shader else ""
	return {air = "blend_add" in code or "blend_mul" in code or "depth_test_disabled" in code, clear = _see_through.search(code) != null and not "ALPHA_SCISSOR" in code, front = not "cull_front" in code, back = "cull_disabled" in code or "cull_front" in code}

# ---- Which lie in one place ---------------------------------------------------------------

## Pairs of faces of two forms in one plane: [face, face, area, middle], in the first one's own space. rel: from the second to the first.
func _compare(one: Form, two: Form, rel: Transform3D, same: bool) -> Array:
	var found := []
	var box := (one.box.intersection((rel * two.box).grow(0.001)) if not same else one.box).grow(0.001)
	var by := _planes(one.faces if same else one.within(box), box, false)
	if by.is_empty():
		return found
	var with := {}
	if same:
		with = _planes(one.faces, box, true)
	else:
		var near: Array[Face] = []
		var back := rel.affine_inverse() * box
		var mirrored := rel.basis.determinant() < 0.0
		for g: Face in two.within(back):
			if _apart(g, back.position, back.end):
				continue
			var f := Face.new()
			f.at = Vector3i(g.at.x, g.at.z, g.at.y) if mirrored else g.at
			f.a = rel * g.a; f.b = rel * (g.c if mirrored else g.b); f.c = rel * (g.b if mirrored else g.c)
			f.n = (f.c - f.a).cross(f.b - f.a).normalized(); f.d = f.n.dot(f.a); f.paint = g.paint
			f.lo = f.a.min(f.b).min(f.c); f.hi = f.a.max(f.b).max(f.c)
			near.append(f)
		with = _planes(near, box, true)
	for key: Vector4i in with:
		if by.has(key):
			_sift(by[key], with[key], same, one, two, same, found)
	return found

static func _apart(f: Face, lo: Vector3, hi: Vector3) -> bool:
	return f.lo.x > hi.x or f.lo.y > hi.y or f.lo.z > hi.z or f.hi.x < lo.x or f.hi.y < lo.y or f.hi.z < lo.z

## The faces that reach into the box, by the plane they lie in; round: also under the planes next to it, for what lies on the border of two
func _planes(faces: Array[Face], box: AABB, round: bool) -> Dictionary:
	var by := {}
	var mid := box.get_center()
	# How far two leaning planes that meet within the box can be apart in its middle
	var off := clampf(box.size.length() * 0.5 * LEAN, 0.002, 0.02)
	for f in faces:
		if _apart(f, box.position, box.end):
			continue
		var d := f.n.dot(f.a - mid)
		if not round:
			by.get_or_add(Vector4i(floori(f.n.x * TURN + 0.37), floori(f.n.y * TURN + 0.37), floori(f.n.z * TURN + 0.37), floori(d / off)), []).append(f)
			continue
		var lo := Vector4i(floori((f.n.x - LEAN) * TURN + 0.37), floori((f.n.y - LEAN) * TURN + 0.37), floori((f.n.z - LEAN) * TURN + 0.37), floori((d - off) / off))
		var hi := Vector4i(floori((f.n.x + LEAN) * TURN + 0.37), floori((f.n.y + LEAN) * TURN + 0.37), floori((f.n.z + LEAN) * TURN + 0.37), floori((d + off) / off))
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					for w in range(lo.w, hi.w + 1):
						by.get_or_add(Vector4i(x, y, z, w), []).append(f)
	return by

## Every face of the one list with those of the other that it may lie over, in the order they come along the longest side
func _sift(list: Array, others: Array, itself: bool, one: Form, two: Form, same: bool, found: Array) -> void:
	var lo: Vector3 = list[0].lo
	var hi: Vector3 = list[0].hi
	for f: Face in list:
		lo = lo.min(f.lo); hi = hi.max(f.hi)
	var x := (hi - lo).max_axis_index()
	list = list.duplicate()
	list.sort_custom(func(p: Face, q: Face) -> bool: return p.lo[x] < q.lo[x])
	var from := PackedFloat32Array()
	var long := 0.0
	for f: Face in list:
		from.append(f.lo[x])
		long = maxf(long, f.hi[x] - f.lo[x])
	for g: Face in others:
		for i in range(from.bsearch(g.lo[x] - long - 0.001), list.size()):
			var f: Face = list[i]
			if f.lo[x] > g.hi[x]:
				break
			if itself and f.get_instance_id() >= g.get_instance_id() or _apart(f, g.lo, g.hi):
				continue
			if one.paints[f.paint].clear and two.paints[g.paint].clear:
				continue
			# A scanned rock is one rock: where it folds, both sides are the same stone
			if same and f.paint == g.paint and one.paints[f.paint].title.get_file().begins_with("scan_"):
				continue
			var hit := _overlap(f, g)
			if hit and not _alike(one, f, two, g, hit[1], same):
				found.append([f, g, hit[0], hit[1]])

## Two faces in the same paint, with the same wear and the same part of the picture on them: which is in front makes no difference.
## Some paints also differ from piece to piece.
func _alike(one: Form, f: Face, two: Form, g: Face, at: Vector3, same: bool) -> bool:
	var mat: Material = one.paints[f.paint].mat
	if mat != two.paints[g.paint].mat or not same and (not mat is ShaderMaterial or (mat as ShaderMaterial).get_shader_parameter(&"local_space") or "MODEL_MATRIX[3]" in (mat as ShaderMaterial).shader.code):
		return false
	var c := _look(one, f, at)
	var d := _look(two, g, at)
	var uv: Vector2 = c[1] - d[1]
	return absf(c[0].r - d[0].r) + absf(c[0].g - d[0].g) + absf(c[0].b - d[0].b) + absf(c[0].a - d[0].a) < 0.15 and (one.paints[f.paint].everywhere or (uv - uv.round()).length() < 0.02)

func _look(form: Form, f: Face, at: Vector3) -> Array:
	var w := Geometry3D.get_triangle_barycentric_coords(at, f.a, f.b, f.c)
	var c: PackedColorArray = form.looks[f.paint][0]
	var u: PackedVector2Array = form.looks[f.paint][1]
	return [c[f.at.x] * w.x + c[f.at.y] * w.y + c[f.at.z] * w.z if c else Color.WHITE, u[f.at.x] * w.x + u[f.at.y] * w.y + u[f.at.z] * w.z if u else Vector2.ZERO]

func _overlap(f: Face, g: Face) -> Array:
	var u := (f.b - f.a).normalized()
	var w := f.n.cross(u)
	var p := PackedVector2Array([Vector2.ZERO, Vector2(u.dot(f.b - f.a), w.dot(f.b - f.a)), Vector2(u.dot(f.c - f.a), w.dot(f.c - f.a))])
	var q := PackedVector2Array([Vector2(u.dot(g.a - f.a), w.dot(g.a - f.a)), Vector2(u.dot(g.b - f.a), w.dot(g.b - f.a)), Vector2(u.dot(g.c - f.a), w.dot(g.c - f.a))])
	var area := 0.0
	var best := 0.0
	var mid := Vector3.ZERO
	# The gap between the two over a place in the plane
	var slope := Vector2(g.n.dot(u), g.n.dot(w))
	var gap := g.n.dot(f.a - g.a)
	var leaning := f.n.distance_squared_to(g.n) < LEAN * LEAN
	for poly in Geometry2D.intersect_polygons(p, q):
		if leaning:
			poly = _clip(_clip(poly, slope, gap - NEAR), -slope, -gap - NEAR)
		elif Array(poly).any(func(r: Vector2) -> bool: return absf(slope.dot(r) + gap) > NEAR):
			continue
		var sum := 0.0
		var c := Vector2.ZERO
		for i in poly.size():
			sum += poly[i].cross(poly[(i + 1) % poly.size()])
			c += poly[i]
		sum = absf(sum) * 0.5
		area += sum
		if sum > best:
			best = sum
			c /= poly.size()
			mid = f.a + u * c.x + w * c.y
	return [area, mid] if area > 1e-7 else []

## The part of a polygon where slope * place + rest is not above nothing
static func _clip(poly: PackedVector2Array, slope: Vector2, rest: float) -> PackedVector2Array:
	var kept := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var x := slope.dot(a) + rest
		var y := slope.dot(b) + rest
		if x <= 0.0:
			kept.append(a)
		if x < 0.0 and y > 0.0 or x > 0.0 and y < 0.0:
			kept.append(a.lerp(b, x / (x - y)))
	return kept

## Everything against its neighbours. Pieces on the grid stand to each other in the same few ways, so each way is looked at once.
func _meet() -> void:
	for t in things:
		_note(t, t, t.form.own)
	var cells := {}
	for i in things.size():
		var lo := Vector3i((things[i].box.position / 4.0 - Vector3.ONE * 0.001).floor())
		var hi := Vector3i((things[i].box.end / 4.0 + Vector3.ONE * 0.001).floor())
		if (hi - lo).x * (hi - lo).y * (hi - lo).z > 4000:
			continue
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					cells.get_or_add(Vector3i(x, y, z), []).append(i)
	var done := {}
	var jobs := []
	var uses := []
	for list: Array in cells.values():
		for a in list.size():
			for b in range(a + 1, list.size()):
				var i := mini(list[a], list[b])
				var j := maxi(list[a], list[b])
				if done.has(Vector2i(i, j)):
					continue
				done[Vector2i(i, j)] = true
				if not things[i].box.grow(0.001).intersects(things[j].box):
					continue
				var one := things[i]
				var two := things[j]
				var rel := one.at.affine_inverse() * two.at
				var key := [one.form, two.form, rel.basis.x.snappedf(0.001), rel.basis.y.snappedf(0.001), rel.basis.z.snappedf(0.001), rel.origin.snappedf(0.0002)]
				if not _pairs.has(key):
					_pairs[key] = jobs.size()
					jobs.append([one.form, two.form, rel, []])
				uses.append([one, two, _pairs[key]])
	var job := WorkerThreadPool.add_group_task(func(k: int) -> void: jobs[k][3] = _compare(jobs[k][0], jobs[k][1], jobs[k][2], false), jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(job)
	for use: Array in uses:
		_note(use[0], use[1], jobs[use[2]][3])

func _note(one: Thing, two: Thing, found: Array) -> void:
	var planes := {}
	for hit: Array in found:
		var f: Face = hit[0]
		var g: Face = hit[1]
		var key := [(f.n * 20.0).round(), roundi(f.d * 200.0), f.paint, g.paint]
		var fight: Fight = planes.get(key)
		var where := one.at * (hit[3] as Vector3)
		if not fight:
			fight = Fight.new()
			fight.one = one; fight.two = two
			fight.plane = (one.at.basis.inverse().transposed() * f.n).normalized()
			fight.paints = "%s / %s" % [one.form.paints[f.paint].title, two.form.paints[g.paint].title]
			planes[key] = fight
		fight.area += hit[2]
		fight.where += where * (hit[2] as float)
		fight.spots.append(where)
	for fight: Fight in planes.values():
		if fight.area >= LEAST:
			fight.where /= fight.area
			fights.append(fight)

# ---- What can be seen ---------------------------------------------------------------------

func _keep_seen(top: Node) -> void:
	_front = PhysicsServer3D.space_create()
	_ray.hit_back_faces = false
	_ray.hit_from_inside = false
	_collect(top)
	_collect_rock(false)
	for i in items.size():
		_embody(i)
	for i in 3:
		await top.get_tree().physics_frame
	for space in _spaces:
		_states.append(PhysicsServer3D.space_get_direct_state(space))
	var eyes := _walked(top)
	for eye in eyes:
		_eyes_by.get_or_add(Vector3i((eye / 5.0).floor()), []).append(eye)
	var kept: Array[Fight] = []
	for fight in fights:
		if eyes.is_empty() or _in_sight(fight):
			kept.append(fight)
		else:
			unseen_fights.append(fight)
	fights = kept

## Where the eyes of somebody who walks or crawls there from a start or a checkpoint can be. The mesh also lies on roofs and in shut rooms.
func _walked(top: Node) -> PackedVector3Array:
	var points := PackedVector3Array()
	var part := PackedInt32Array()
	for region: NavigationRegion3D in top.find_children("*", "NavigationRegion3D", true, false):
		if not region.navigation_mesh:
			continue
		var first := points.size()
		points.append_array(region.global_transform * region.navigation_mesh.get_vertices())
		part.append_array(range(first, points.size()))
		for k in region.navigation_mesh.get_polygon_count():
			var poly := region.navigation_mesh.get_polygon(k)
			for v in poly:
				part[_root(part, first + v)] = _root(part, first + poly[0])
	var cells := {}
	for i in points.size():
		cells.get_or_add(Vector3i((points[i] / 2.0).floor()), []).append(i)
	var at := func(p: Vector3) -> int:
		var best := -1
		var far := 2.0
		var c := Vector3i((p / 2.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for i: int in cells.get(c + Vector3i(x, y, z), []):
						if points[i].distance_to(p) < far:
							far = points[i].distance_to(p)
							best = i
		return _root(part, best) if best >= 0 else -1
	var been := {}
	for node: Node3D in top.find_children("*", "Node3D", true, false):
		if node is Player or node is Checkpoint or node is Pickup:
			been[at.call(node.global_position)] = true
	been.erase(-1)
	var ways := []
	for link: NavigationLink3D in top.find_children("*", "NavigationLink3D", true, false):
		var a: int = at.call(link.global_transform * link.start_position)
		var b: int = at.call(link.global_transform * link.end_position)
		ways.append([a, b])
		if link.bidirectional:
			ways.append([b, a])
	var more := true
	while more:
		more = false
		for way: Array in ways:
			if been.has(way[0]) and way[1] >= 0 and not been.has(way[1]):
				been[way[1]] = true
				more = true
	var eyes := {}
	for i in points.size():
		if been.has(_root(part, i)):
			for up: float in [0.8, 1.6]:
				var eye := points[i] + Vector3.UP * up
				eyes[Vector3i((eye / Vector3(1.5, 0.75, 1.5)).floor())] = eye
	print("     %d places to look from; %d parts of the mesh of %d" % [eyes.size(), been.size(), range(points.size()).filter(func(i: int) -> bool: return _root(part, i) == i).size()])
	return PackedVector3Array(eyes.values())

func _in_sight(fight: Fight) -> bool:
	var near := []
	var most := minf(40.0, sqrt(fight.area / 2e-6))
	var lo := Vector3i(((fight.where - Vector3.ONE * most) / 5.0).floor())
	var hi := Vector3i(((fight.where + Vector3.ONE * most) / 5.0).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				for eye: Vector3 in _eyes_by.get(Vector3i(x, y, z), []):
					var to := eye - fight.where
					var far := to.length()
					var up := to.dot(fight.plane) / maxf(far, 0.01)
					# Smaller than a few pixels from there, or seen edge on
					if up > 0.05 and far < most and fight.area * up > far * far * 2e-6:
						near.append([far, eye])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var step := maxi(1, fight.spots.size() / 6)
	for k in range(0, near.size(), maxi(1, near.size() / 200)):
		for s in range(0, fight.spots.size(), step):
			if _open_to(near[k][1], fight.spots[s] + fight.plane * 0.002):
				fight.eye = near[k][1]
				return true
	return false

func _open_to(eye: Vector3, spot: Vector3) -> bool:
	_ray.from = eye
	_ray.to = spot
	var skip: Array[RID] = []
	for turn in 6:
		_ray.exclude = skip
		var hit := cast()
		if not hit:
			return true
		var node := items[_by_body[hit.rid]].node
		if not _glass(node) and not _opens(node):
			return false
		skip.append(hit.rid)
	return false

## A door that is shut now may stand open later.
func _opens(node: Node) -> bool:
	while node and node != _top:
		if node is Door:
			return true
		node = node.get_parent()
	return false

func title_of(fight: Fight) -> String:
	return "%s in %s" % [fight.one.name, fight.two.name] if fight.one != fight.two else "%s in itself" % fight.one.name
