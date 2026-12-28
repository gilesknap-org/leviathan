class_name Hung extends Afloat
# Looks at every poster and sign of a level that is in the tree: whether its whole face is free, and how it lies on its wall.
# A sheet is a kit piece (poster_, sign_, notice_) or a lettered face of a mesh built to measure. For each: how much of its face is inside the
# wall or close behind something (buried), how much stands further behind something (behind), how far its rim is from the wall (gap), and how
# much of the wall under it is not one flat face (uneven: a seam, a pipe, a corner, an opening).
# On its own: POSTERS=l1_station run.sh test posters

## What lies this close over a face hides it for good; what is further off can be looked round.
const NEAR := 0.12
const FAR := 0.7
const SHUT := 4.0
const STEP := 0.045
## A wall's dents, then its joints and bolts: the evener place comes first
const EVEN := [0.0025, 0.006, 0.01]
## How far the lowest point of a sheet lies before its wall
const CLEAR := 0.003
const PIECES := "^(poster_|sign_(?!stake)|notice_|noticeboard)"
## Paints with a picture or words on them, a level's own as well: n_drill, s_valves, Heights' sheets of signs
const LETTERED := "(^|/)((sign|poster|name)_|[nptwfs]_[a-z0-9]+$|(fascias|signs|posters|stalls)(_lit)?$)"

class Sheet:
	var name := ""
	var node: Node3D
	var slot := -1
	var item := -1
	var at := Vector3.ZERO
	var face := Vector3.ZERO
	var wide := 0.0
	var tall := 0.0
	var points := PackedVector3Array()
	var buried := 0.0
	var behind := 0.0
	var gap := 0.0
	var uneven := 0.0
	var free := false            # has no wall behind it: hangs from rods or stands on posts
	var by := {}
	var wall := {}

var sheets: Array[Sheet] = []
var _piece := RegEx.create_from_string(PIECES)
var _lettered := RegEx.create_from_string(LETTERED)

func look(top: Node) -> Array[Sheet]:
	_top = top
	_own = own_rules(Game.level_id)
	_ray.hit_back_faces = true
	_ray.hit_from_inside = false
	_front = PhysicsServer3D.space_create()
	_collect(top)
	_collect_rock(false)
	for i in items.size():
		_embody(i)
	for i in 3:
		await top.get_tree().physics_frame
	for space in _spaces:
		_states.append(PhysicsServer3D.space_get_direct_state(space))
	for i in items.size():
		var it := items[i]
		var piece := it.name.get_slice(":", 1) if ":" in it.name else it.name
		if _piece.search(piece) and it.parts:
			var xf: Transform3D = it.parts[0][1]
			_sheet(piece, it.node, i, _front_of((it.parts[0][0] as Geom).shape.get_faces(), xf, -xf.basis.z.normalized()), -xf.basis.z.normalized())
	for m: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh is ArrayMesh and not m.mesh.resource_path.begins_with("res://world/kit/"):
			for s in m.mesh.get_surface_count():
				var title := (m.mesh as ArrayMesh).surface_get_name(s)
				if _lettered.search(title):
					_plates(title, m, s)
	for s in sheets:
		_judge(s)
	return sheets

## Corners of the faces that look towards n
func _front_of(faces: PackedVector3Array, xf: Transform3D, n: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for t in range(0, faces.size() - 2, 3):
		var a := xf * faces[t]
		var b := xf * faces[t + 1]
		var c := xf * faces[t + 2]
		var up := (c - a).cross(b - a)
		if up.normalized().dot(n) > 0.6:
			out.append_array([a, b, c])
	return out

## A mesh can hold several: each flat piece whose triangles share corners is one
func _plates(title: String, m: MeshInstance3D, s: int) -> void:
	var a := m.mesh.surface_get_arrays(s)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var at: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var of := PackedInt32Array(range(v.size()))
	var first := {}
	for i in v.size():
		of[_root(of, i)] = _root(of, first.get_or_add(v[i].snappedf(0.0005), i))
	for t in range(0, at.size() - 2, 3):
		of[_root(of, at[t + 1])] = _root(of, at[t])
		of[_root(of, at[t + 2])] = _root(of, at[t])
	var by := {}
	for t in range(0, at.size() - 2, 3):
		by.get_or_add(_root(of, at[t]), PackedVector3Array()).append_array([v[at[t]], v[at[t + 1]], v[at[t + 2]]])
	for faces: PackedVector3Array in by.values():
		var up := Vector3.ZERO
		for t in range(0, faces.size() - 2, 3):
			up += (faces[t + 2] - faces[t]).cross(faces[t + 1] - faces[t])
		up = (m.global_basis * up).normalized()
		_sheet(title, m, -1, _front_of(faces, m.global_transform, up), up)

func _sheet(title: String, node: Node3D, item: int, faces: PackedVector3Array, n: Vector3) -> void:
	if faces.is_empty():
		return
	var s := Sheet.new()
	s.name = title; s.node = node; s.item = item; s.face = n
	var side := (Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).cross(n).normalized()
	var up := n.cross(side)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p in faces:
		lo = lo.min(Vector2(side.dot(p), up.dot(p)))
		hi = hi.max(Vector2(side.dot(p), up.dot(p)))
	s.wide = hi.x - lo.x
	s.tall = hi.y - lo.y
	# A grid over it, each point lifted on to the face it falls in
	var many := Vector2i(((hi - lo) / STEP).ceil()).clampi(3, 40)
	for x in many.x + 1:
		for y in many.y + 1:
			var q := lo + (hi - lo) * (Vector2(0.006, 0.006) + Vector2(x, y) / Vector2(many) * 0.988)
			for t in range(0, faces.size() - 2, 3):
				var a := Vector2(side.dot(faces[t]), up.dot(faces[t]))
				var b := Vector2(side.dot(faces[t + 1]), up.dot(faces[t + 1]))
				var c := Vector2(side.dot(faces[t + 2]), up.dot(faces[t + 2]))
				if Geometry2D.point_is_inside_triangle(q, a, b, c):
					var plane := Plane(faces[t], faces[t + 1], faces[t + 2])
					var hit = plane.intersects_ray(side * q.x + up * q.y + n * (n.dot(faces[t]) + 1.0), -n)
					if hit != null:
						s.points.append(hit)
						break
	if s.points.size() < 4:
		return
	s.at = side * (lo.x + hi.x) * 0.5 + up * (lo.y + hi.y) * 0.5 + n * n.dot(faces[0])
	sheets.append(s)

func _judge(s: Sheet) -> void:
	var skip: Array[RID] = []
	if s.item >= 0:
		skip.append(items[s.item].body)
	var walls := []
	var near := 0
	var far := 0
	for p in s.points:
		var round_it := _shut_in(p, s.face, skip)
		if round_it:
			near += 1
			walls.append(INF)
			s.by[round_it] = s.by.get(round_it, 0) + 1
			continue
		_ray.exclude = skip
		_ray.from = p + s.face * FAR
		_ray.to = p + s.face * 0.0004
		var hit := cast()
		if hit:
			# The nearest thing over it counts, not the furthest
			var last := hit
			var turns := 0
			while turns < 12:
				turns += 1
				_ray.from = last.position - s.face * 0.0005
				if s.face.dot(_ray.from - _ray.to) <= 0.0:
					break
				var next := cast()
				if not next:
					break
				last = next
			var off: float = s.face.dot(last.position - p)
			if off < NEAR:
				near += 1
			else:
				far += 1
			var title := "%s%s" % [items[_by_body[last.rid]].name, "" if off < NEAR else " (%.2f off)" % snappedf(off, 0.05)]
			s.by[title] = s.by.get(title, 0) + 1
		_ray.from = p - s.face * 0.0004
		_ray.to = p - s.face * 0.3
		hit = cast()
		walls.append(s.face.dot(p - hit.position) if hit else INF)
		if hit:
			var title := items[_by_body[hit.rid]].name
			s.wall[title] = s.wall.get(title, 0) + 1
	var n := float(s.points.size())
	s.buried = near / n
	s.behind = far / n
	var held := walls.filter(func(w: float) -> bool: return w < INF)
	s.free = held.size() < n * 0.25
	if s.free:
		return
	var deep := []
	for i in s.points.size():
		deep.append(s.face.dot(s.points[i]) - walls[i])
	var sorted := deep.filter(func(d: float) -> bool: return d > -INF)
	sorted.sort()
	var mid: float = sorted[sorted.size() / 2]
	s.uneven = deep.filter(func(d: float) -> bool: return absf(d - mid) > 0.012).size() / n
	held.sort()
	s.gap = held[int(held.size() * 0.9)]

## What the point lies inside of: a duct or a cupboard, seen from its inner side both before the face and behind it
func _shut_in(p: Vector3, face: Vector3, skip: Array[RID]) -> String:
	var body := _inner_side(p, face, skip)
	if not body.is_valid():
		return ""
	var others := skip.duplicate()
	for turn in 6:
		_ray.exclude = others
		_ray.from = p
		_ray.to = p - face * SHUT
		var hit := cast()
		if not hit:
			return ""
		if hit.rid == body:
			return items[_by_body[body]].name if _inner_side(p, -face, others) == body else ""
		others.append(hit.rid)
	return ""

## The first body that way, if what is seen of it is the back of a face
func _inner_side(p: Vector3, way: Vector3, skip: Array[RID]) -> RID:
	_ray.exclude = skip
	_ray.from = p + way * 0.0004
	_ray.to = p + way * SHUT
	var hit := cast()
	if not hit:
		return RID()
	_ray.hit_back_faces = false
	var outer := cast()
	_ray.hit_back_faces = true
	return RID() if outer and outer.position.distance_to(hit.position) < 0.001 else hit.rid

# ---- Where else it could hang --------------------------------------------------------------

## The nearest places on the same wall where the whole of a sheet lies free on one even face: [{by: along and up, at}]
func places(s: Sheet, most := 3.0, evens := EVEN) -> Array:
	var side := (Vector3.UP if absf(s.face.y) < 0.9 else Vector3.RIGHT).cross(s.face).normalized()
	var up := s.face.cross(side)
	var ways := []
	for x in range(-int(most / 0.05), int(most / 0.05) + 1):
		for y in range(-8, 9):
			ways.append(Vector2(x, y) * 0.05)
	ways.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(a.x) + absf(a.y) * 1.5 < absf(b.x) + absf(b.y) * 1.5)
	var skip: Array[RID] = []
	if s.item >= 0:
		skip.append(items[s.item].body)
	var out := []
	for even: float in evens:
		for way: Vector2 in ways:
			if out.any(func(o: Dictionary) -> bool: return (o.by as Vector2).distance_to(way) < 0.4):
				continue
			var found := _place(s, side * way.x + up * way.y, side, up, skip, even)
			if found:
				found.by = way
				found.even = even
				out.append(found)
				if out.size() == 5:
					return out
	return out

func _place(s: Sheet, by: Vector3, side: Vector3, up: Vector3, skip: Array[RID], even: float) -> Dictionary:
	var c := s.at + by
	var w := s.wide * 0.5 + 0.03
	var h := s.tall * 0.5 + 0.03
	var depth := NAN
	var least := NAN
	var on := ""
	for few: bool in [true, false]:
		var spots := PackedVector2Array()
		if few:
			for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				for y: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					spots.append(Vector2(x * w, y * h))
		else:
			for line: float in [-0.93, -0.4, 0.13, 0.71]:
				for k in range(int(w * 2.0 / 0.006) + 1):
					spots.append(Vector2(k * 0.006 - w, line * h))
				for k in range(int(h * 2.0 / 0.006) + 1):
					spots.append(Vector2(line * w, k * 0.006 - h))
		for p in spots:
			_ray.exclude = skip
			_ray.from = c + side * p.x + up * p.y + s.face * (FAR + 0.3)
			_ray.to = c + side * p.x + up * p.y - s.face * 0.3
			var hit := cast()
			if not hit:
				return {}
			var d: float = s.face.dot(hit.position)
			var it := items[_by_body[hit.rid]]
			if is_nan(depth):
				if absf(hit.normal.dot(s.face)) < 0.99 or not ("wall" in it.name or "Shell" in it.name or it.rule == &"ground") or it.name.contains("Chunk_"):
					return {}
				depth = d
				least = d
				on = it.name
			depth = maxf(depth, d)
			least = minf(least, d)
			if depth - least > even:
				return {}
	# As deep as its lowest point allows
	var low := INF
	for p in s.points:
		low = minf(low, s.face.dot(p) - depth)
	return {at = c + s.face * (CLEAR - low), on = on}
