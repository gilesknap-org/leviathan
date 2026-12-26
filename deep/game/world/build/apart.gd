class_name Apart extends Doubled
# Draws surfaces apart that lie in one plane and would flicker (doubled.gd): one of the two steps back by a millimetre, which nobody sees.
# The dark filling gives way to everything, otherwise the larger face to the smaller one that lies on it. Shapes and routes stay as they are.
# set_apart.gd does it to the kit and to a level's geo.scn.

const STEP := 0.001
const ROUNDS := 8
const DARK := "steel_dark"

## What part() needs to know of a mesh. Not on a worker's thread: the renderer would wait for the one that waits for it.
static func take(mesh: ArrayMesh) -> Dictionary:
	var all := range(mesh.get_surface_count())
	return {surfaces = (mesh.get("_surfaces") as Array).duplicate(true), paints = all.map(mesh.surface_get_material), arrays = all.map(mesh.surface_get_arrays), names = all.map(mesh.surface_get_name)}

static func put(mesh: ArrayMesh, done: Dictionary) -> void:
	mesh.set("_surfaces", done.surfaces)

## What a mesh looks like once it is drawn apart: {first, left: how much lay in one place before and after, moved: corners, surfaces}. put() lays it on.
func part(mesh: Dictionary) -> Dictionary:
	var surfaces: Array = mesh.surfaces
	var paints: Array = mesh.paints
	var arrays: Array = mesh.arrays
	var names: Array = mesh.names
	# Corners in one spot belong together, and so do the faces between them: a plate, a bolt, a sheet
	var spots := []
	var parts := []
	# What only touches at a corner can still be told apart by the faces that share corners outright
	var sheets := []
	for a: Array in arrays:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var first := {}
		var spot := PackedInt32Array()
		var of := PackedInt32Array()
		var sheet := PackedInt32Array(range(v.size()))
		for i in v.size():
			spot.append(first.get_or_add(v[i].snappedf(0.00005), i))
			of.append(i)
		var at: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, at.size() - 2, 3):
			for k in [1, 2]:
				of[Afloat._root(of, spot[at[t + k]])] = Afloat._root(of, spot[at[t]])
				sheet[Afloat._root(sheet, at[t + k])] = Afloat._root(sheet, at[t])
		spots.append(spot)
		parts.append(of)
		sheets.append(sheet)
	var moved := {}
	var first_area := 0.0
	var left := 0.0
	for turn in ROUNDS:
		var form := form_of(arrays, paints, names, AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0))
		var hits := _compare(form, form, Transform3D.IDENTITY, true)
		left = hits.reduce(func(sum: float, h: Array) -> float: return sum + h[2], 0.0)
		if turn == 0:
			first_area = left
		if left < 0.00002 or turn == ROUNDS - 1:
			break
		# How much of a part lies in a plane
		var loose: bool = turn >= ROUNDS / 2
		var plane := func(f: Face) -> Array:
			var s: int = form.paints[f.paint].surface
			return [s, Afloat._root(sheets[s], f.at.x) if loose else Afloat._root(parts[s], spots[s][f.at.x]), f.n.snappedf(0.02), snappedf(f.d, 0.001)]
		var size := {}
		var faces := {}
		for f: Face in form.faces:
			var key: Array = plane.call(f)
			size[key] = size.get(key, 0.0) + (f.c - f.a).cross(f.b - f.a).length()
			faces.get_or_add(key, []).append(f)
		var back := {}
		for h: Array in hits:
			var p: Array = plane.call(h[0])
			var q: Array = plane.call(h[1])
			if p[0] == q[0] and p[1] == q[1]:
				continue
			var dark: Array = [p, q].map(func(k: Array) -> bool: return names[k[0]] == DARK)
			var second: bool = dark[1] if dark[0] != dark[1] else size[q] > size[p] if not is_equal_approx(size[p], size[q]) else q > p
			back[q if second else p] = (h[1] if second else h[0]).n
		if back.is_empty():
			if loose:
				break
			continue
		var shift := {}
		for key: Array in back:
			for f: Face in faces[key]:
				for i in [f.at.x, f.at.y, f.at.z]:
					shift.get_or_add([key[0], i if loose else spots[key[0]][i]], {})[back[key].snappedf(0.02)] = back[key]
		for s in arrays.size():
			var v: PackedVector3Array = arrays[s][Mesh.ARRAY_VERTEX]
			for i in v.size():
				for n: Vector3 in shift.get([s, i if loose else spots[s][i]], {}).values():
					v[i] -= n * STEP
					moved[[s, i]] = true
			arrays[s][Mesh.ARRAY_VERTEX] = v
	for s in surfaces.size():
		if not moved.keys().any(func(k: Array) -> bool: return k[0] == s):
			continue
		assert(not surfaces[s].format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var v: PackedVector3Array = arrays[s][Mesh.ARRAY_VERTEX]
		var bytes: PackedByteArray = surfaces[s].vertex_data
		var head := v.to_byte_array()
		surfaces[s].vertex_data = head + bytes.slice(head.size())
		var box := AABB(v[0], Vector3.ZERO)
		for p in v:
			box = box.expand(p)
		surfaces[s].aabb = box
	return {first = first_area, left = left, moved = moved.size(), surfaces = surfaces}

## How far whole pieces of a level step back from each other: {node: {instance: way}}. Only where somebody can see it, and only what geo.scn holds.
func steps(geo: Node) -> Dictionary:
	var ways := {}
	for fight in fights:
		if fight.one == fight.two:
			continue
		var pair := [fight.one, fight.two].filter(func(t: Thing) -> bool: return geo.is_ancestor_of(t.node))
		if pair.is_empty():
			continue
		var gives: Thing = pair[0]
		if pair.size() == 2:
			var dark := Array(fight.paints.split(" / ")).map(func(p: String) -> bool: return p == DARK)
			var small := pair[1].box.get_volume() < pair[0].box.get_volume() as bool
			gives = pair[int(dark[1])] if dark[0] != dark[1] else pair[int(small)]
		var of: Dictionary = ways.get_or_add(gives.node, {})
		var way: Vector3 = of.get(gives.slot, Vector3.ZERO)
		# One step for each side of the piece, however many of its faces lie there
		if way.dot(-fight.plane) < STEP * 0.5:
			of[gives.slot] = way - fight.plane * STEP
	return ways
