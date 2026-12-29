extends Node
# What is thrown about (flesh, casings, torn-off parts) never grows: at the end of its life it shrinks away from the size it had.

const PICTURED := ["blood", "pale", "a casing", "a plain part", "a torn-off part"]

func run() -> Array[String]:
	var bad: Array[String] = []
	var off := Fx._off
	if off:
		# Without a picture nothing is thrown. Here it is.
		Fx._off = false
		Fx._make_gib_parts()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)
	var part := BoxMesh.new()
	part.size = Vector3(0.3, 0.6, 0.3)
	var throws: Array[Callable] = [
		func() -> void: Fx.gibs(Vector3.UP, Vector3.UP, 6),
		func() -> void: Fx.gibs(Vector3.UP, Vector3.UP, 6, true),
		func() -> void: Fx.casing(&"shell", Vector3.UP, Vector3.UP),
		func() -> void: Fx.scrap(part, null, Transform3D(Basis.IDENTITY, Vector3.UP), Vector3.UP, 0.09, 25.0, &"gib", true),
		func() -> void: Fx.limb(Node3D.new(), Transform3D(Basis.IDENTITY, Vector3.UP), Vector3.UP, 0.09, 25.0, &"gib", true),
	]
	# The second time round every piece has been something else before.
	for turn in 2:
		if turn == 1:
			while Fx._gibs.size() < Fx.GIBS:
				Fx.casing(&"collar", Vector3.UP, Vector3.UP)
			for g in Fx._gibs:
				g.retire()
		for i in throws.size():
			Fx._gib_next = i * 7
			throws[i].call()
			var out := Fx._gibs.filter(func(g: Gib) -> bool: return g.visible)
			var sizes := out.map(func(g: Gib) -> float: return _across(g))
			var most := 0.0
			for g: Gib in out:
				g._age = g._life - 0.1
			for tick in 50:
				await get_tree().physics_frame
				for k in out.size():
					most = maxf(most, _across(out[k]) / sizes[k])
					if out[k].visible and out[k]._age > out[k]._life + 0.25 and _across(out[k]) > sizes[k] * 0.55:
						most = maxf(most, 9.0)
			if out.is_empty() or out.any(func(g: Gib) -> bool: return g.visible):
				bad.append("%s: %d thrown, and not all gone" % [PICTURED[i], out.size()])
			if out.any(func(g: Gib) -> bool: return g._carried != null):
				bad.append("%s: still held after it has gone" % PICTURED[i])
			if most > 1.01:
				bad.append("%s, %s time: grows to %.1f times its size before it goes" % [PICTURED[i], ["first", "second"][turn], most])
	Fx._off = off
	Fx.clear()
	ground.queue_free()
	return bad

func _across(g: Gib) -> float:
	return g.mesh.scale.x * (g.mesh.mesh.get_aabb().size.length() if g.mesh.mesh else 1.0)
