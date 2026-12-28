extends Node
# The bores behind the Switchyard's end walls (puzzles/switchyard/yard_bore.gd), in the Workings as they are put together: nobody gets
# into them, nothing of the level hangs in them, and they come near no other room.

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
	level.queue_free()
	return bad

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
