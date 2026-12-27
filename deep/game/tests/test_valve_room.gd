extends Node
# What two must read in Station Nine's valve room can be read: the gauge, the crest and the cards stand clear of the wall they
# hang on, straight on and at an angle, and nothing cuts the sign by the ladder, for two or for one.
#   run.sh test valve_room

const ROOM := AABB(Vector3(-20.6, -4.2, -52.6), Vector3(13.2, 4.4, 9.2))
const EYES := -2.4
## What stands further off than this from a face can be walked round.
const NEAR := 0.6
## A face may be this much behind something: the wall's grain is 2 mm.
const CLEAR := 0.001
const SIGN := "name_u_safe_room"

var bad: Array[String] = []
var _solids: Array = []

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://valve_room_%d.json" % OS.get_process_id()
	SaveFile.erase()
	for two: bool in [true, false]:
		Coop.active = two
		Coop.paired = two
		var level := await Afloat.open(&"l1_station", get_tree())
		_collect(level)
		if two:
			_faces(level.get_node(^"Play/PairValves"))
		_sign(level, two)
		_solids.clear()
		level.queue_free()
		Game.level = null
		Coop.active = false
		Coop.paired = false
		for i in 4:
			await get_tree().process_frame
	SaveFile.erase()
	SaveFile.path = old
	return bad

func _collect(top: Node) -> void:
	for n: Node in top.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		if g is MeshInstance3D and g.mesh:
			_solid(g, g.mesh, g.global_transform)
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			# The dummy renderer keeps no transforms, the buffer does
			var row: PackedFloat32Array = (g as MultiMeshInstance3D).multimesh.buffer
			var wide: int = row.size() / maxi(g.multimesh.instance_count as int, 1)
			for i in g.multimesh.instance_count:
				var r := row.slice(i * wide, i * wide + 12)
				if r.size() == 12:
					_solid(g, g.multimesh.mesh, g.global_transform * Transform3D(Vector3(r[0], r[4], r[8]), Vector3(r[1], r[5], r[9]), Vector3(r[2], r[6], r[10]), Vector3(r[3], r[7], r[11])))

func _solid(node: Node, mesh: Mesh, at: Transform3D) -> void:
	var box := at * mesh.get_aabb()
	if box.intersects(ROOM) and box.size.length() < 200.0:
		_solids.append([node, mesh.generate_triangle_mesh(), at.affine_inverse(), box])

## What stands between the eye and a point, except what is `own`.
func _before(eye: Vector3, point: Vector3, own: Array) -> Node:
	var span := AABB(eye, Vector3.ZERO).expand(point)
	for s: Array in _solids:
		if not s[1] or s[0] in own or own.any(func(o: Node) -> bool: return o.is_ancestor_of(s[0])) or not (s[3] as AABB).grow(0.01).intersects(span):
			continue
		var a: Vector3 = s[2] * eye
		var b: Vector3 = s[2] * point
		if (s[1] as TriangleMesh).intersect_segment(a, b):
			return s[0]
	return null

## The share of a flat face that is hidden, and by what. `face`: its middle, turned so that +Z looks at the reader.
func _hidden(face: Transform3D, wide: float, tall: float, eye: Vector3, own: Array, round := false, near := INF) -> Array:
	var shut := 0
	var all := 0
	var by := {}
	for i in 21:
		for j in 15:
			var at := Vector2((i / 20.0 - 0.5) * wide, (j / 14.0 - 0.5) * tall) * 0.98
			if round and at.length() > wide * 0.49:
				continue
			all += 1
			var point := face * Vector3(at.x, at.y, CLEAR)
			var in_the_way := _before(point.move_toward(eye, near), point, own)
			if in_the_way:
				shut += 1
				by[String(in_the_way.get_parent().name) + "/" + in_the_way.name] = true
	return [float(shut) / all, ", ".join(by.keys())]

func _read(what: String, face: Transform3D, wide: float, tall: float, own: Array, round := false) -> void:
	var off := face.basis.z.normalized()
	for turn: float in [0.0, -50.0, 50.0]:
		var eye := face.origin + off.rotated(Vector3.UP, deg_to_rad(turn)) * 1.6
		eye.y = EYES
		var got := _hidden(face, wide, tall, eye, own, round, NEAR)
		print("VALVES %s from %+.0f degrees: %.0f %% hidden %s" % [what, turn, got[0] * 100.0, got[1]])
		if got[0] > 0.0:
			bad.append("%s, from %+.0f degrees: %.0f %% of it is behind %s" % [what, turn, got[0] * 100.0, got[1]])

func _faces(room: PairValves) -> void:
	var v := room.valves
	var lids: Array = room.covers.duplicate()
	# The front of the disc, and its own needle and marks lie on it
	for d: Array in [["the gauge", v._main_needle, 0.45], ["water gauge 1", v._needles[0], 0.22], ["water gauge 2", v._needles[1], 0.22],
			["water gauge 3", v._needles[2], 0.22], ["water gauge 4", v._needles[3], 0.22]]:
		var dial := (d[1] as Node3D).get_parent() as Node3D
		_read(d[0], dial.global_transform.translated_local(Vector3(0, 0, 0.026)), d[2] * 2.0, d[2] * 2.0, [dial] + lids, true)
	var crest: Node3D = v.get_node(^"Crest")
	_read("the crest", crest.global_transform.translated_local(Vector3(0, 0, 0.031)), 0.44, 0.44, [crest] + lids)
	for c in ValveSet.CARDS:
		var card: Node3D = v._papers.get_node("Card%d" % c)
		_read("card %d" % (c + 1), card.global_transform.translated_local(Vector3(0, 0, 0.016)), 1.3, 1.5, [card] + lids)
	# A board that stands off the wall runs in something that stands on it, at both ends
	for lid: Mover in room.covers:
		for end: float in [-1.0, 1.0]:
			var edge := AABB(lid.global_position + Vector3(end * lid.size.x * 0.5, -lid.size.y * 0.5, 0), Vector3(0, lid.size.y, 0)).grow(0.006)
			var held := room.get_children().any(func(n: Node) -> bool:
				if not n is MeshInstance3D:
					return false
				var box := (n as MeshInstance3D).global_transform * (n as MeshInstance3D).mesh.get_aabb()
				return box.intersects(edge) and minf(absf(box.position.z - PairValves.WALL), absf(box.end.z - PairValves.WALL)) < 0.32)
			if not held:
				bad.append("%s stands off the wall at x %.2f with nothing to hold it" % [lid.name, edge.get_center().x])
	# Shut, the boards cover what they are there to cover, and touch nothing
	for lid: Array in [[room.covers[0], v._papers], [room.covers[1], crest]]:
		var back := absf((lid[0] as Mover).global_position.z - PairValves.WALL) - (lid[0] as Mover).size.z * 0.5
		var most := 0.0
		for m: MeshInstance3D in (lid[1] as Node).find_children("*", "MeshInstance3D", true, false):
			var box := m.global_transform * m.mesh.get_aabb()
			most = maxf(most, maxf(absf(box.position.z - PairValves.WALL), absf(box.end.z - PairValves.WALL)))
		print("VALVES %s: its back is %.0f mm from the middle of the wall, what it covers comes to %.0f mm" % [lid[0].name, back * 1000.0, most * 1000.0])
		if most > back:
			bad.append("%s runs through what it covers, by %.0f mm" % [lid[0].name, (most - back) * 1000.0])

func _sign(level: Node, two: bool) -> void:
	var seen := 0
	for m: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or not m.mesh is ArrayMesh:
			continue
		for s in m.mesh.get_surface_count():
			if not (m.mesh as ArrayMesh).surface_get_name(s).ends_with(SIGN):
				continue
			seen += 1
			var box := AABB()
			var first := true
			for p: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var at := m.global_transform * p
				box = AABB(at, Vector3.ZERO) if first else box.expand(at)
				first = false
			print("VALVES the sign, for %s: %s to %s" % ["two" if two else "one", box.position.snappedf(0.01), box.end.snappedf(0.01)])
			var face := Transform3D(Basis(Vector3.UP, PI * 0.5), box.get_center())
			# As one comes to the ladder's foot: through the glass door, along the wheels, from two steps away and from one
			for eye: Vector3 in [Vector3(-10.0, EYES, -46.4), Vector3(-13.0, EYES, -46.2), Vector3(-15.4, EYES, -46.8), Vector3(-16.6, EYES, -47.4)]:
				var got := _hidden(face, box.size.z, box.size.y, eye, [m])
				print("VALVES   from %s: %.0f %% hidden %s" % [eye, got[0] * 100.0, got[1]])
				if got[0] > 0.0:
					bad.append("the sign SAFE ROOM, for %s, from %s: %.0f %% of it is behind %s" % ["two" if two else "one", eye, got[0] * 100.0, got[1]])
	if seen != 1:
		bad.append("the sign SAFE ROOM is there %d times for %s" % [seen, "two" if two else "one"])
