extends Node
# The bores behind the Switchyard's end walls (puzzles/switchyard/yard_bore.gd), in the Workings as they are put together: nobody gets
# into them, nothing of the level hangs in them, and they come near no other room. The ground is whole in both mouths, and what is solid in
# the yard is what was solid before there were bores (yard_solids.txt: middle and size of each box, for one and for two), but for two posts.

## The only two that moved: they stood in what are now the mouths.
const MOVED := {"(-11.75, 3.20, -10.40)": "(-11.75, 3.20, -12.00)", "(11.75, 3.20, -10.40)": "(11.75, 3.20, -12.00)"}

var bad: Array[String] = []

func run() -> Array[String]:
	var level: Node3D = load("res://levels/l2_workings/l2_workings.tscn").instantiate()
	add_child(level)
	for i in 3:
		await get_tree().physics_frame
	var yard := level.find_children("*", "SwitchyardPuzzle", true, false)[0] as SwitchyardPuzzle
	for bore: YardBore in [YardBore.to_west(yard), YardBore.to_east(yard)]:
		_shut(yard, bore)
		_clear(level, yard, bore)
		_whole_ground(yard, bore)
	level.queue_free()
	var solid := PackedStringArray()
	for two: bool in [false, true]:
		solid.append_array(await _solids(two))
	var list := FileAccess.get_file_as_string("res://tests/yard_solids.txt").strip_edges()
	for post: String in MOVED:
		list = list.replace(post, MOVED[post])
	var was := list.split("\n")
	for line in was:
		if line not in solid:
			bad.append("no longer solid: " + line)
	for line in solid:
		if line not in was:
			bad.append("solid now: " + line)
	if solid.size() != was.size():
		bad.append("%d solid shapes instead of %d" % [solid.size(), was.size()])
	return bad

func _solids(two: bool) -> PackedStringArray:
	SwitchyardPuzzle.for_two = two
	var yard: SwitchyardPuzzle = load("res://puzzles/switchyard/switchyard.tscn").instantiate()
	add_child(yard)
	await get_tree().physics_frame
	var out := PackedStringArray()
	for s: CollisionShape3D in yard.find_children("*", "CollisionShape3D", true, false):
		var size := (s.shape as BoxShape3D).size
		var box := yard.global_transform.affine_inverse() * s.global_transform * AABB(size * -0.5, size)
		out.append("%s, layer %d: %.2v, %.2v" % ["two" if two else "one", (s.get_parent() as CollisionObject3D).collision_layer, box.get_center(), box.size])
	yard.queue_free()
	SwitchyardPuzzle.for_two = false
	out.sort()
	return out

## Looking down through the gate from where somebody crouches, one sees ground wherever one looks.
func _whole_ground(yard: SwitchyardPuzzle, bore: YardBore) -> void:
	var ground := []
	for part: String in ["Shell", "Ballast", "Bore%s/Bore" % bore.title.capitalize()]:
		for m: MeshInstance3D in yard.get_node(part).find_children("*", "MeshInstance3D", true, false):
			ground.append([(yard.global_transform.affine_inverse() * m.global_transform).affine_inverse(), m.mesh.generate_triangle_mesh()])
	for beside: float in [-1.0, 0.0, 1.0]:
		var eye := Vector3(bore.dir * 11.6, PlayerMotor.EYE_CROUCHED, SwitchyardPuzzle.MIDDLE + beside)
		for i in 30:
			for k in 27:
				var to := Vector3(bore.dir * (11.75 + 0.04 * i), 0, SwitchyardPuzzle.MIDDLE - 1.27 + 2.54 * k / 26.0)
				var past := to + (to - eye).normalized() * 0.4
				if not ground.any(func(g: Array) -> bool: return not (g[1] as TriangleMesh).intersect_segment(g[0] * eye, g[0] * past).is_empty()):
					bad.append("one sees through the ground of the bore %s at %s" % [bore.title, to])
					return

## The wall is as solid in the mouth as beside it.
func _shut(yard: SwitchyardPuzzle, bore: YardBore) -> void:
	for y: float in [0.3, 1.1, 1.9, 2.6]:
		for z: float in [-1.25, -0.6, 0.0, 0.6, 1.25]:
			var from := yard.to_global(Vector3(bore.dir * 11.2, y, SwitchyardPuzzle.MIDDLE + z))
			var hit := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + yard.global_basis * Vector3(bore.dir * 6.0, 0, 0), Layers.WORLD))
			if not hit or absf(yard.to_local(hit.position).x) > 12.05:
				bad.append("one gets into the bore %s at height %.1f, %.2f beside the middle" % [bore.title, y, z])
				return

func _clear(level: Node3D, yard: SwitchyardPuzzle, bore: YardBore) -> void:
	var line := []
	var s := 0.4
	while s < bore.long:
		line.append(yard.to_global(bore.at(s)))
		s += 0.4
	var seen := 0
	for m: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if yard.is_ancestor_of(m) or not m.mesh or not m.is_visible_in_tree():
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		if not line.any(func(p: Vector3) -> bool: return box.grow(YardBore.HALF + 0.6).has_point(p + Vector3.UP)):
			continue
		seen += 1
		var worst := 99.0
		var where := Vector3.ZERO
		for i in m.mesh.get_surface_count():
			var part := m.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = part[Mesh.ARRAY_VERTEX]
			var used := {}
			for k: int in (part[Mesh.ARRAY_INDEX] if part[Mesh.ARRAY_INDEX] else range(points.size())):
				used[k] = true
			for k: int in used:
				var at := m.global_transform * points[k]
				if at.y < yard.global_position.y - 0.3 or at.y > yard.global_position.y + YardBore.CROWN + 0.6 or not box.has_point(at):
					continue
				for p: Vector3 in line:
					var off := Vector2(at.x - p.x, at.z - p.z).length()
					if off < worst:
						worst = off
						where = at
		if worst < YardBore.HALF + 0.45:
			bad.append("%s is in the bore %s: %.2f m from its middle at %s" % [m.name, bore.title, worst, where])
	print("     bore %s: %d parts of the level looked at" % [bore.title, seen])
