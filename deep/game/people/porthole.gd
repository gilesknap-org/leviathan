@tool
extends RefCounted
# The glass and brass in diver.helmet have 24 and 28 sectors. Unequal normals
# across the joins break up the highlight. Split just the window in the angular
# direction, preserving the old texture islands, crease edges and head weights.
const AXIS := Vector3(0.0, -0.06982913, -0.99755897)
const BRASS := [Vector2(112,100), Vector2(112,139), Vector2(107,149), Vector2(97,153), Vector2(90,149), Vector2(88,128)]
const GLASS := [Vector2(93,128), Vector2(84,142), Vector2(62,154), Vector2(34,162.5), Vector2(0,165.5)]

static func finish(scene: Node, who: String) -> void:
	var glass := scene.find_child(who + "_visor", true, false) as MeshInstance3D
	var helmet := scene.find_child(who + "_helmet", true, false) as MeshInstance3D
	var mm := 0.00095 if who == "moss" else 0.001
	var points: PackedVector3Array = glass.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var pole := points[0]
	for point in points:
		if point.dot(AXIS) > pole.dot(AXIS):
			pole = point
	var centre := pole - 165.5 * mm * AXIS
	_round(helmet, centre, mm, BRASS)
	_round(glass, centre, mm, GLASS)

static func _round(piece: MeshInstance3D, centre: Vector3, mm: float, profile: Array) -> void:
	var arrays := piece.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var radii := {}
	for i in points.size():
		var delta := (points[i] - centre) / mm
		var radial := delta.slide(AXIS)
		var cut := Vector2(radial.length(), delta.dot(AXIS))
		for j in profile.size():
			var sample: Vector2 = profile[j]
			if cut.distance_to(sample) < 0.35:
				radii[i] = radial.normalized() if sample.x > 0 else Vector3.ZERO
				# Average the two directions of the lathe section, including
				# vertices duplicated at the UV cuts and hard edges.
				var incoming: Vector2 = sample - profile[maxi(j-1,0)]
				var outgoing: Vector2 = profile[mini(j+1,profile.size()-1)] - sample
				var tangent := (incoming.normalized() + outgoing.normalized()).normalized()
				var normal := radial.normalized() * tangent.y - AXIS * tangent.x
				arrays[Mesh.ARRAY_NORMAL][i] = normal if sample.x > 0 else AXIS
				break
	if radii.size() < 96:
		push_error("Window profile no longer matches " + piece.name)
		return
	var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var result := PackedInt32Array()
	var midpoints := {}
	for at in range(0, triangles.size(), 3):
		var a := triangles[at]
		var b := triangles[at+1]
		var c := triangles[at+2]
		if a in radii and b in radii and c in radii:
			_sector(arrays, radii, midpoints, centre, result, a, b, c)
		else:
			result.append_array([a,b,c])
	arrays[Mesh.ARRAY_INDEX] = result
	# The tangent-space bake compensates for the old faceted normals.
	# Only the reshaped brass should ignore that compensation.
	if profile == BRASS:
		var mask := PackedColorArray()
		mask.resize(arrays[Mesh.ARRAY_VERTEX].size())
		mask.fill(Color.WHITE)
		for i: int in radii:
			mask[i] = Color(0, 1, 1)
		arrays[Mesh.ARRAY_COLOR] = mask
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, piece.mesh.surface_get_material(0))
	maker.generate_lods(40.0, 60.0, [])
	piece.mesh = maker.get_mesh()

# The source simplifier sometimes spans two sectors with a single triangle.
# Split every shared edge by the same angular rule, including those diagonals.
static func _sector(arrays: Array, radii: Dictionary, cache: Dictionary, centre: Vector3,
		out: PackedInt32Array, a: int, b: int, c: int) -> void:
	var tri := [a,b,c]
	var worst := cos(deg_to_rad(4.0))
	var edge := -1
	for i in 3:
		var u: Vector3 = radii[tri[i]]
		var v: Vector3 = radii[tri[(i+1)%3]]
		if u != Vector3.ZERO and v != Vector3.ZERO and u.dot(v) < worst:
			edge = i
			worst = u.dot(v)
	if edge == -1:
		out.append_array(tri)
		return
	var left: int = tri[edge]
	var right: int = tri[(edge+1)%3]
	var opposite: int = tri[(edge+2)%3]
	var mid := _half(arrays, radii, cache, centre, left, right)
	_sector(arrays, radii, cache, centre, out, left, mid, opposite)
	_sector(arrays, radii, cache, centre, out, mid, right, opposite)

static func _half(arrays: Array, radii: Dictionary, cache: Dictionary, centre: Vector3, a: int, b: int) -> int:
	var key := Vector2i(mini(a,b), maxi(a,b))
	if key in cache:
		return cache[key]
	var i: int = arrays[Mesh.ARRAY_VERTEX].size()
	var u: Vector3 = arrays[Mesh.ARRAY_VERTEX][a] - centre
	var v: Vector3 = arrays[Mesh.ARRAY_VERTEX][b] - centre
	var direction: Vector3 = (radii[a] + radii[b]).normalized()
	var depth := (u + v).dot(AXIS) * 0.5
	var radius := (u.slide(AXIS).length() + v.slide(AXIS).length()) * 0.5
	arrays[Mesh.ARRAY_VERTEX].append(centre + AXIS * depth + direction * radius)
	arrays[Mesh.ARRAY_NORMAL].append((arrays[Mesh.ARRAY_NORMAL][a] + arrays[Mesh.ARRAY_NORMAL][b]).normalized())
	arrays[Mesh.ARRAY_TEX_UV].append((arrays[Mesh.ARRAY_TEX_UV][a] + arrays[Mesh.ARRAY_TEX_UV][b]) * 0.5)
	for j in 4:
		# Both rings are rigid on the head bone.
		for key4 in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_TANGENT]:
			arrays[key4].append(arrays[key4][4*a+j])
	radii[i] = direction
	cache[key] = i
	return i
