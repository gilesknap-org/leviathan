class_name LooseRock extends RefCounted
# Finds pieces of a level's own rock that hang free: the noise that roughens it can eat right through a thin place, and what was beyond it
# is left in the air. The builder (cavekit.py) leaves the small ones out; afloat.gd tells of the rest.

var pieces: Array[Dictionary] = []      # {faces, volume}, in the world
var rest := {}                          # mesh node -> its triangles without them

## nodes: the chunks, which share the points along their edges.
func _init(nodes: Array[MeshInstance3D]) -> void:
	var known := {}
	var points := PackedVector3Array()
	var parent := PackedInt32Array()
	var tris: Array[PackedInt32Array] = []
	for node in nodes:
		var index := PackedInt32Array()
		for s in node.mesh.get_surface_count():
			var a := node.mesh.surface_get_arrays(s)
			var own := PackedInt32Array()
			for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
				var at := node.global_transform * p
				var key := Vector3i((at * 500.0).round())
				var i: int = known.get(key, -1)
				if i < 0:
					i = parent.size()
					known[key] = i
					parent.append(i)
					points.append(at)
				own.append(i)
			for i: int in a[Mesh.ARRAY_INDEX]:
				index.append(own[i])
		for t in range(0, index.size(), 3):
			var r := _root(parent, index[t])
			for k: int in [1, 2]:
				var b := _root(parent, index[t + k])
				if b != r:
					parent[b] = r
		tris.append(index)
	var count := {}
	var volume := {}
	for index in tris:
		for t in range(0, index.size(), 3):
			var r := _root(parent, index[t])
			count[r] = count.get(r, 0) + 1
			# Rock with air round it is wound one way, a hollow in the rock the other
			volume[r] = volume.get(r, 0.0) - points[index[t]].dot(points[index[t + 1]].cross(points[index[t + 2]])) / 6.0
	var most := 0
	for r: int in count:
		most = maxi(most, count[r])
	var faces := {}
	var sides := {}         # how often each edge of them is used
	for r: int in count:
		if count[r] < most and volume[r] > 0.0005:
			faces[r] = PackedVector3Array()
			sides[r] = {}
	for index in tris:
		for t in range(0, index.size(), 3):
			var r := _root(parent, index[t])
			if faces.has(r):
				for k in 3:
					var a := index[t + k]
					var b := index[t + (k + 1) % 3]
					var e := Vector2i(mini(a, b), maxi(a, b))
					sides[r][e] = sides[r].get(e, 0) + 1
	for r: int in sides:
		# A sheet with an open edge is ground cut off at the end of the level, and no piece
		if sides[r].values().any(func(n: int) -> bool: return n != 2):
			faces.erase(r)
	for n in nodes.size():
		var back := nodes[n].global_transform.affine_inverse()
		var left := PackedVector3Array()
		for t in range(0, tris[n].size(), 3):
			var r := _root(parent, tris[n][t])
			for k in 3:
				if faces.has(r):
					faces[r].append(points[tris[n][t + k]])
				else:
					left.append(back * points[tris[n][t + k]])
		rest[nodes[n]] = left
	for r: int in faces:
		pieces.append({faces = faces[r], volume = volume[r]})

static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i
