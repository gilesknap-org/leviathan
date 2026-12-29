extends Node

func run() -> Array[String]:
	var bad: Array[String] = []
	var e := Host.new()
	add_child(e)
	var marks := e.model.wounds
	var arm := e.model.part_node(&"arm_l")
	for i in 15:
		var hit := Hit.make(2, &"rivet", null, arm.global_position + Vector3.UP * 0.001 * i, Vector3.RIGHT)
		hit.part = &"arm_l"
		e.damaged.emit(hit)
	if marks.history.size() != 12 or marks._indices.size() != 12:
		bad.append("wound budget lost")
	else:
		for i in marks.history.size():
			var row: Array = marks.history[i]
			if not marks._offsets[i].is_equal_approx(row[1] + row[3]) or not is_equal_approx(marks._radii[i], row[2]):
				bad.append("inset lost alignment with the oldest retained wound")
		var sk := e.model.skeleton
		var place: Vector3 = sk.global_transform * sk.get_bone_global_pose(marks._indices[0]) * (marks.history[0][1] as Vector3)
		if place.distance_to(arm.global_position + Vector3.UP * 0.003) > 0.0001:
			bad.append("wound did not keep its address")
	marks._clock += 18.0
	var snapshot := marks.snapshot()
	if snapshot.size() != 12 or not is_equal_approx(snapshot[0][1], 0.75):
		bad.append("late join reset drying age")
	var seen := {}
	var codes := [&"rivet", &"melee", &"blast", &"fire"]
	for i in codes.size():
		var strike := Hit.make(4, codes[i], null, arm.global_position, Vector3.RIGHT)
		e.damaged.emit(strike)
		var stamp: Array = marks.history.back()
		seen[stamp[7]] = true
		if stamp[6] != i or not is_zero_approx(stamp[4].dot(stamp[5])):
			bad.append("stamp type or projection changed")
	if seen.size() < 2:
		bad.append("all impacts shared one edge")
	var copy := Host.new()
	add_child(copy)
	for entry: Array in marks.snapshot():
		copy.model.wounds.add_mark(entry[0], entry[1])
	if marks.history != copy.model.wounds.history or marks._tiles != copy.model.wounds._tiles:
		bad.append("a late join changed wound style")
	copy.free()
	var fire := Hit.make(4, &"fire", null, e.aim_point(), Vector3.UP)
	e.damaged.emit(fire)
	if marks.history.back()[2] >= 0.0:
		bad.append("missing burn")
	e._die(fire)
	if marks.history.size() != 12:
		bad.append("death removed the wounds")
	e.free()
	var fresh := Host.new()
	add_child(fresh)
	if fresh.model.wounds.history:
		bad.append("wounds shared between bodies")
	fresh.free()
	return bad
