class_name LinkChain extends MultiMeshInstance3D
# A chain of links along a way. No body: it shows what hangs on what.

const LINK := 0.1
const THICK := 0.013

static func make(parent: Node3D, id: String, colour := "6a5038") -> LinkChain:
	var c := LinkChain.new()
	c.name = id
	var ring := TorusMesh.new()
	ring.inner_radius = 0.022
	ring.outer_radius = 0.022 + THICK * 2.0
	ring.rings = 10
	ring.ring_segments = 5
	c.multimesh = MultiMesh.new()
	c.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	c.multimesh.mesh = ring
	c.material_override = Build.paint(colour, 0.75, 0.55)
	parent.add_child(c)
	return c

func lay(way: PackedVector3Array) -> void:
	var step := LINK * 0.74
	var links: Array[Transform3D] = []
	var left := 0.0
	for i in way.size() - 1:
		var far := way[i].distance_to(way[i + 1])
		if far < 0.001:
			continue
		var along := (way[i + 1] - way[i]) / far
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var at := left
		while at <= far:
			# Each stands across the one before.
			var out := side if links.size() % 2 else along.cross(side)
			links.append(Transform3D(Basis(out.cross(along), out, along * (LINK / (2.0 * (0.022 + THICK * 2.0)))), way[i] + along * at))
			at += step
		left = at - far
	multimesh.instance_count = links.size()
	for i in links.size():
		multimesh.set_instance_transform(i, links[i])
