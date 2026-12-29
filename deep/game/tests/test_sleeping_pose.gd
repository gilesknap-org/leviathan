extends "res://tests/test_kept_places.gd"
# The four in the court of the Fever lie asleep, as they are first seen, after a load and on coming again; they come up smoothly, and
# their hitboxes stay where they were. What else sleeps does so as it did.

const FEVER := "res://levels/l4_fever/l4_fever.tscn"
const KINDS: Array[String] = ["warden", "skitter", "foreman", "brood", "stalker", "spitter"]

func run() -> Array[String]:
	await open(FEVER)
	_court("at first")
	var kept := {l4_fever = place.save_state()}
	var w := _kin("A")
	w.wake()
	var last := w.model.position.y
	for i in 60:
		await get_tree().physics_frame
		check(w.model.position.y >= last and w.model.position.y - last < 0.02, "it jumps as it gets up: %.3f to %.3f" % [last, w.model.position.y])
		last = w.model.position.y
	check(last == 0.0 and not w.model._frozen, "it does not come up to where it stands: %.3f" % last)
	# What can be hit is not low while what is seen of it comes up
	w = _kin("C")
	w.wake()
	var low := 0.0
	for i in 12:
		await get_tree().physics_frame
		w.model.move(0.0, 1.0 / 60.0)            # nobody thinks for them in the court
		low = maxf(low, w.model._followers.map(func(f: Array) -> float:
			return absf(f[0].global_position.y + w.model.position.y - (w.model.skeleton.global_transform * w.model.skeleton.get_bone_global_pose(f[1]) * (f[2] as Vector3)).y)).max())
	check(low < 0.02, "its hitboxes are %.3f m from where it can be hit" % low)
	await close()
	await open(FEVER, {}, "", kept)
	_court("after a load")
	await close()
	await open(FEVER, {warden_truce = true})
	await ticks(20)
	for id in ["C", "D"]:
		check(_head(_kin(id)) > 1.2 and _kin(id).model.position.y == 0.0, "%s lies there after the meeting, its head %.2f m up" % [id, _head(_kin(id))])
	await close()
	await open("res://tests/arena.tscn")
	for kind in KINDS:
		var e: Enemy = load("res://enemies/%s.tscn" % kind).instantiate()
		e.dormant = true
		e.position = Vector3(0, 0.05, -10)
		place.add_child(e)
		e.senses.close()
		await ticks(3)
		check(_as_made(e), "%s no longer sleeps as it did" % kind)
		e.free()
	await close()
	return bad

func _kin(id: String) -> Enemy:
	return place.find_child("Kin" + id, true, false)

func _head(e: Enemy) -> float:
	return e.model.bone_position("head").y - e.global_position.y

func _court(when: String) -> void:
	for id: String in ["A", "B", "C", "D"]:
		var e := _kin(id)
		check(e.dormant and _head(e) < 0.7, "%s: %s stands on stiff legs, its head %.2f m up" % [when, id, _head(e)])
		check(e.model.position.y < 0.0 and e.model.position.y > -0.1, "%s: %s does not rest on the floor" % [when, id])
		check(_boxes_as_made(e), "%s: the hitboxes of %s have moved" % [when, id])
	check(_as_made(place.find_child("Nurse", true, false)), "%s: the Nurse is not as she was" % when)

func _as_made(e: Enemy) -> bool:
	var skeleton := e.model.skeleton
	return range(skeleton.get_bone_count()).all(func(b: int) -> bool:
		return skeleton.get_bone_global_pose(b).origin.distance_to(skeleton.get_bone_global_rest(b).origin) < 0.02) and _boxes_as_made(e)

func _boxes_as_made(e: Enemy) -> bool:
	return e.model._followers.all(func(f: Array) -> bool:
		return f[0].global_position.distance_to(e.global_transform * e.model._scene.transform * (e.model.skeleton.get_bone_global_rest(f[1]) * (f[2] as Vector3))) < 0.08)
