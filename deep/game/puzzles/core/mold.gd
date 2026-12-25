class_name Mold
# Shapes things out of boxes, turned profiles, bent pipes and cut plates, and pours them into as few meshes as possible.
# Materials are WorldMaterials names; vertex colour is what those shaders read: wear on edges, grime, wet, open.
#   var m := Mold.new(); m.block("wood", size, at); m.build(self, "Table")

class Bag:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()

var _bags := {}
var _solids: Array = []
## Dirt on everything poured from now on, 0 to 1.
var grime := 0.12
## Moves everything poured from now on.
var place := Transform3D.IDENTITY

func _bag(material: String) -> Bag:
	if not _bags.has(material):
		_bags[material] = Bag.new()
	return _bags[material]

func _put(b: Bag, at: Vector3, normal: Vector3, wear: float, uv := Vector2.ZERO, dirt := -1.0, open := 1.0) -> void:
	b.v.append(place * at)
	b.n.append((place.basis * normal).normalized())
	b.c.append(Color(wear, grime if dirt < 0.0 else dirt, 0.0, open))
	b.u.append(uv)

## A triangle seen from the side its normals point to.
func _tri(b: Bag, p: Array, nn: Array, w: Array, uv: Array = []) -> void:
	var order := [0, 1, 2]
	if ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(nn[0] + nn[1] + nn[2]) > 0.0:
		order = [0, 2, 1]
	for i: int in order:
		_put(b, p[i], nn[i], w[i], uv[i] if uv else Vector2.ZERO)

func _quad(b: Bag, p: Array, nn: Array, w: Array, uv: Array = []) -> void:
	_tri(b, [p[0], p[1], p[2]], [nn[0], nn[1], nn[2]], [w[0], w[1], w[2]], [uv[0], uv[1], uv[2]] if uv else [])
	_tri(b, [p[0], p[2], p[3]], [nn[0], nn[2], nn[3]], [w[0], w[2], w[3]], [uv[0], uv[2], uv[3]] if uv else [])

static func _xf(at: Variant) -> Transform3D:
	return at if at is Transform3D else Transform3D(Basis.IDENTITY, at)

# ---- shapes ------------------------------------------------------------

## A box with worn, bevelled edges, centred on `at` (a position or a Transform3D).
func block(material: String, size: Vector3, at: Variant, bevel := -1.0, solid := false, surface := &"metal") -> Mold:
	var xf := _xf(at)
	var h := size * 0.5
	var r := minf(minf(size.x, minf(size.y, size.z)) * 0.18, 0.02) if bevel < 0.0 else minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.95)
	var b := _bag(material)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var p := []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var q := Vector3.ZERO
				q[axis] = h[axis] * side
				q[u] = c.x * (h[u] - r)
				q[v] = c.y * (h[v] - r)
				p.append(xf * q)
			var nn := xf.basis * normal
			_quad(b, p, [nn, nn, nn, nn], [0.3, 0.3, 0.3, 0.3])
			if r <= 0.0:
				continue
			for other: float in [-1.0, 1.0]:
				var second := Vector3.ZERO
				second[u] = other
				var strip := []
				for e: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]:
					var q := Vector3.ZERO
					q[axis] = side * (h[axis] - r * e.x)
					q[u] = other * (h[u] - r * (1.0 - e.x))
					q[v] = e.y * (h[v] - r)
					strip.append(xf * q)
				var n1 := xf.basis * (normal * 0.8 + second * 0.2)
				var n2 := xf.basis * (normal * 0.2 + second * 0.8)
				_quad(b, strip, [n1, n1, n2, n2], [1.0, 1.0, 1.0, 1.0])
	if r > 0.0:
		for i in 8:
			var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
			var k := h - Vector3.ONE * r
			var nn := (xf.basis * s).normalized()
			_tri(b, [xf * (Vector3(h.x, k.y, k.z) * s), xf * (Vector3(k.x, h.y, k.z) * s), xf * (Vector3(k.x, k.y, h.z) * s)], [nn, nn, nn], [1.0, 1.0, 1.0])
	if solid:
		solid_box(size, xf, surface)
	return self

## A profile (radius, height) turned about +Y. Sharp where the profile bends more than `crease` degrees.
func lathe(material: String, profile: Array, at: Variant, sides := 24, crease := 38.0, arc := TAU) -> Mold:
	var xf := _xf(at)
	var b := _bag(material)
	var count := profile.size()
	var flat: Array[Vector2] = []
	for i in count - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		flat.append(Vector2(d.y, -d.x).normalized())
	for i in count - 1:
		var a: Vector2 = profile[i]
		var z: Vector2 = profile[i + 1]
		if a.distance_to(z) < 0.00001:
			continue
		var na := flat[i]
		var nz := flat[i]
		var wa := 0.25
		var wz := 0.25
		if i > 0:
			if absf(rad_to_deg(flat[i - 1].angle_to(flat[i]))) < crease:
				na = (flat[i - 1] + flat[i]).normalized()
			else:
				wa = 0.9
		if i < count - 2:
			if absf(rad_to_deg(flat[i + 1].angle_to(flat[i]))) < crease:
				nz = (flat[i + 1] + flat[i]).normalized()
			else:
				wz = 0.9
		for s in sides:
			var t0 := arc * s / sides
			var t1 := arc * (s + 1) / sides
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var p := [d0 * a.x + Vector3.UP * a.y, d1 * a.x + Vector3.UP * a.y, d1 * z.x + Vector3.UP * z.y, d0 * z.x + Vector3.UP * z.y]
			var nn := [d0 * na.x + Vector3.UP * na.y, d1 * na.x + Vector3.UP * na.y, d1 * nz.x + Vector3.UP * nz.y, d0 * nz.x + Vector3.UP * nz.y]
			for k in 4:
				p[k] = xf * (p[k] as Vector3)
				nn[k] = xf.basis * (nn[k] as Vector3)
			var uv := [Vector2(float(s) / sides, 0), Vector2(float(s + 1) / sides, 0), Vector2(float(s + 1) / sides, 1), Vector2(float(s) / sides, 1)]
			if a.x < 0.00001:
				_tri(b, [p[0], p[2], p[3]], [nn[0], nn[2], nn[3]], [wa, wz, wz], [uv[0], uv[2], uv[3]])
			elif z.x < 0.00001:
				_tri(b, [p[0], p[1], p[2]], [nn[0], nn[1], nn[2]], [wa, wa, wz], [uv[0], uv[1], uv[2]])
			else:
				_quad(b, p, nn, [wa, wa, wz, wz], uv)
	return self

## A drum standing on `at`: radius, height, edges broken by `bevel`.
func drum(material: String, radius: float, height: float, at: Variant, sides := 24, bevel := -1.0) -> Mold:
	var r := minf(radius, height) * 0.12 if bevel < 0.0 else bevel
	return lathe(material, [Vector2(0, 0), Vector2(radius - r, 0), Vector2(radius, r), Vector2(radius, height - r), Vector2(radius - r, height), Vector2(0, height)], at, sides)

func ball(material: String, radius: float, at: Variant, sides := 16, squash := 1.0) -> Mold:
	var profile := []
	var rows := maxi(sides / 2, 4)
	for i in rows + 1:
		var a := PI * i / rows - PI * 0.5
		profile.append(Vector2(maxf(cos(a) * radius, 0.0), sin(a) * radius * squash))
	return lathe(material, profile, at, sides, 80.0)

## A round ring lying flat on `at`.
func hoop(material: String, radius: float, thick: float, at: Variant, sides := 32, ring := 8) -> Mold:
	var profile := []
	for i in ring + 1:
		var a := TAU * i / ring - PI * 0.5
		profile.append(Vector2(radius + cos(a) * thick, sin(a) * thick))
	return lathe(material, profile, at, sides, 80.0)

## A pipe or wire through points. `radius` may be a number or one per point.
func tube(material: String, points: Array, radius: Variant, sides := 10, caps := true, smooth := 0) -> Mold:
	var line := Mold.curve(points, smooth) if smooth else points
	var b := _bag(material)
	var count := line.size()
	var side := Vector3.UP
	var rings: Array = []
	for i in count:
		var ahead: Vector3 = (line[mini(i + 1, count - 1)] - line[maxi(i - 1, 0)]).normalized()
		if ahead == Vector3.ZERO:
			ahead = Vector3.UP
		if i == 0:
			side = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		var up := ahead.cross(side)
		var r: float = radius[mini(roundi(float(i) * ((radius as Array).size() - 1) / maxi(count - 1, 1)), (radius as Array).size() - 1)] if radius is Array else radius
		var ring := []
		for s in sides:
			var a := TAU * s / sides
			var n := side * cos(a) + up * sin(a)
			ring.append([line[i] + n * r, n])
		rings.append(ring)
	for i in count - 1:
		for s in sides:
			var t := (s + 1) % sides
			var q := [rings[i][s], rings[i][t], rings[i + 1][t], rings[i + 1][s]]
			_quad(b, q.map(func(e: Array) -> Vector3: return e[0]), q.map(func(e: Array) -> Vector3: return e[1]), [0.3, 0.3, 0.3, 0.3],
				[Vector2(float(s) / sides, i), Vector2(float(s + 1) / sides, i), Vector2(float(s + 1) / sides, i + 1), Vector2(float(s) / sides, i + 1)])
	if caps:
		for end: int in [0, count - 1]:
			var n: Vector3 = (line[0] - line[1] if end == 0 else line[count - 1] - line[count - 2]).normalized()
			for s in sides:
				_tri(b, [line[end], rings[end][s][0], rings[end][(s + 1) % sides][0]], [n, n, n], [0.4, 0.9, 0.9])
	return self

## A flat shape (x, y), counter-clockwise, given thickness along +Z from `at`.
func plate(material: String, outline: PackedVector2Array, thick: float, at: Variant, bevel := 0.0) -> Mold:
	var xf := _xf(at)
	var b := _bag(material)
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var face := outline
	if bevel > 0.0:
		var inner := Geometry2D.offset_polygon(outline, -bevel, Geometry2D.JOIN_MITER)
		if inner.size() == 1 and inner[0].size() == outline.size():
			face = _matched(outline, inner[0])
		else:
			bevel = 0.0
	var index := Geometry2D.triangulate_polygon(face)
	for z: float in [0.0, thick]:
		var n := xf.basis * (Vector3.BACK if z > 0.0 else Vector3.FORWARD)
		for i in index.size() / 3:
			var p := []
			for k in 3:
				var q := face[index[i * 3 + k]]
				p.append(xf * Vector3(q.x, q.y, z))
			_tri(b, p, [n, n, n], [0.3, 0.3, 0.3])
	for i in outline.size():
		var a := outline[i]
		var c := outline[(i + 1) % outline.size()]
		var side := Vector2(c.y - a.y, a.x - c.x).normalized()
		var n := xf.basis * Vector3(side.x, side.y, 0)
		_quad(b, [xf * Vector3(a.x, a.y, bevel), xf * Vector3(c.x, c.y, bevel), xf * Vector3(c.x, c.y, thick - bevel), xf * Vector3(a.x, a.y, thick - bevel)], [n, n, n, n], [0.6, 0.6, 0.6, 0.6])
		if bevel > 0.0:
			var fa := face[i]
			var fc := face[(i + 1) % outline.size()]
			for z: float in [0.0, thick]:
				var edge := bevel if z == 0.0 else thick - bevel
				var nn := xf.basis * Vector3(side.x, side.y, -1.0 if z == 0.0 else 1.0).normalized()
				_quad(b, [xf * Vector3(a.x, a.y, edge), xf * Vector3(c.x, c.y, edge), xf * Vector3(fc.x, fc.y, z), xf * Vector3(fa.x, fa.y, z)], [nn, nn, nn, nn], [1.0, 1.0, 1.0, 1.0])
	return self

static func _matched(outer: PackedVector2Array, inner: PackedVector2Array) -> PackedVector2Array:
	var from := 0
	for i in inner.size():
		if inner[i].distance_squared_to(outer[0]) < inner[from].distance_squared_to(outer[0]):
			from = i
	var out := PackedVector2Array()
	for i in inner.size():
		out.append(inner[(from + i) % inner.size()])
	return out

## A flat picture facing +Z of `at`, with proper UVs. For papers, signs and dials.
func card(material: String, size: Vector2, at: Variant, both := false) -> Mold:
	var xf := _xf(at)
	var b := _bag(material)
	var h := size * 0.5
	var p := [xf * Vector3(-h.x, -h.y, 0), xf * Vector3(h.x, -h.y, 0), xf * Vector3(h.x, h.y, 0), xf * Vector3(-h.x, h.y, 0)]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for side: float in ([1.0, -1.0] if both else [1.0]):
		var n := xf.basis * Vector3(0, 0, side)
		_quad(b, p, [n, n, n, n], [0, 0, 0, 0], uv)
	return self

# ---- solidity ----------------------------------------------------------

func solid_box(size: Vector3, at: Variant, surface := &"metal") -> Mold:
	var shape := BoxShape3D.new()
	shape.size = size
	_solids.append([shape, place * _xf(at), surface])
	return self

func solid_drum(radius: float, height: float, at: Vector3, surface := &"metal") -> Mold:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_solids.append([shape, place * Transform3D(Basis.IDENTITY, at + Vector3.UP * height * 0.5), surface])
	return self

## The poured surface itself, for rock.
func solid_faces(material: String, surface: StringName) -> Mold:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_bag(material).v)
	shape.backface_collision = true
	_solids.append([shape, Transform3D.IDENTITY, surface])
	return self

## A second skin, `off` metres behind what is poured of this material and nearer the door than `z`: the rock about a mouth is seen from the
## passage as well, where the level's own rock stops short of it. After solid_faces, for nobody walks into it.
func close(material: String, z: float, off := 0.04) -> Mold:
	var b := _bag(material)
	for i in range(0, b.v.size(), 3):
		if (b.v[i].z + b.v[i + 1].z + b.v[i + 2].z) / 3.0 < z:
			continue
		for k: int in [i, i + 2, i + 1]:
			b.v.append(b.v[k] - b.n[k] * off)
			b.n.append(-b.n[k])
			b.c.append(b.c[k])
			b.u.append(b.u[k])
	return self

# ---- pouring -----------------------------------------------------------

## Makes the node. `own` gives materials for names that are not world materials.
func build(parent: Node3D, title: String, own := {}) -> Node3D:
	var node := Node3D.new()
	node.name = title
	parent.add_child(node)
	var mesh := ArrayMesh.new()
	for id: String in _bags:
		var bag: Bag = _bags[id]
		if bag.v.is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = bag.v
		a[Mesh.ARRAY_NORMAL] = bag.n
		a[Mesh.ARRAY_COLOR] = bag.c
		a[Mesh.ARRAY_TEX_UV] = bag.u
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var m: Material = own[id] if own.has(id) else (PuzzleLook.picture(id.trim_prefix("@")) if id.begins_with("@") else PuzzleLook.kept(id.trim_prefix("~")) if id.begins_with("~") else WorldMaterials.find(id))
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	if mesh.get_surface_count():
		var show := MeshInstance3D.new()
		show.name = "Mesh"
		show.mesh = mesh
		node.add_child(show)
	var bodies := {}
	for s: Array in _solids:
		if not bodies.has(s[2]):
			var made := StaticBody3D.new()
			made.collision_layer = Layers.WORLD
			made.collision_mask = 0
			made.set_meta(&"surface", s[2])
			node.add_child(made)
			bodies[s[2]] = made
		var shape := CollisionShape3D.new()
		shape.shape = s[0]
		shape.transform = s[1]
		bodies[s[2]].add_child(shape)
	return node

# ---- help with places --------------------------------------------------

## Yaw, pitch and roll in degrees at a position.
static func turned(at: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll))).scaled(Vector3.ONE * scale), at)

## +Y of the shape along `up`.
static func along(at: Vector3, up: Vector3) -> Transform3D:
	up = up.normalized()
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), at)

## A soft line through points, `steps` pieces between each two.
static func curve(points: Array, steps := 6) -> Array:
	var out := []
	var last := points.size() - 1
	for i in last:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[i]
		var c: Vector3 = points[i + 1]
		var d: Vector3 = points[mini(i + 2, last)]
		for s in steps:
			out.append(b.cubic_interpolate(c, a, d, float(s) / steps))
	out.append(points[last])
	return out

## A regular outline.
static func disc(radius: float, sides: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		var a := TAU * i / sides + turn
		out.append(Vector2(cos(a), sin(a)) * radius)
	return out
