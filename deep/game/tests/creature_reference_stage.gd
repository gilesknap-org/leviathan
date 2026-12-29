extends Node
# Run on the approved rigs before sculpting. Never derive gameplay sizes from a costume.
# tools/run.sh headless --script res://tests/creature_reference.gd -- <folder>
# Write reference measurements and a trace of the actual hitboxes through a stride and a strike.

func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var trace := FileAccess.open(folder.path_join("hits.txt"), FileAccess.WRITE)
	var sizes := {}
	var rigs := {}
	for id: String in ["host", "skitter", "spitter", "stalker", "warden", "foreman", "brood"]:
		var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
		get_tree().root.add_child(e)
		var m := e.model
		rigs[id] = preload("res://tests/creature_rig.gd").record(m)
		var sk := m.skeleton
		var outline := []
		var loose := {}
		var except: Array = m.info.get("plates", {}).keys() + m.info.get("plates", {}).values() + m.info.get("meshes", {}).get("sacs", []) + [m.info.get("sac_mesh", "")]
		var head := RigHitboxes.bone_for(m, &"head")
		var keep := head if m.info.get("head_bone", "head") in m.info.get("weak_bones", []) else -1
		# The skitter has separate small hitboxes. Keep the original outline
		# for the forced physical-bone test as well.
		if m.info.height >= RigHitboxes.SMALL or id == "skitter":
			for piece in BodyMap._measure(sk, except, keep):
				outline.append(_part(sk, piece))
		for mesh: String in except:
			if mesh and m.skin_mesh(mesh):
				var piece := BodyMap.single(sk, m.skin_mesh(mesh))
				if piece:
					loose[mesh] = _part(sk, piece)
		sizes[id] = {outline = outline, loose = loose}
		for clip: StringName in [&"idle", &"walk", &"run", &"attack_a", &"attack_b", &"spit", &"charge"]:
			if not m.has_clip(clip):
				continue
			m.player.play(clip, 0)
			for i in 8:
				m.player.seek(m.length(clip) * i / 8, true)
				for f in m._followers:
					m._place(f)
				for box in m.hitboxes:
					var shape: Shape3D = box.get_child(0).shape
					var size: Vector3 = shape.size if shape is BoxShape3D else Vector3(shape.radius, shape.height if shape is CapsuleShape3D else 0.0, 0)
					trace.store_line(str([id, clip, i, box.part, box.multiplier, size, box.global_transform, box.collision_layer]))
		e.free()
	var report := FileAccess.open(folder.path_join("creature_rigs.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(rigs, "\t") + "\n")
	var file := FileAccess.open(folder.path_join("body_sizes.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(sizes, "\t", true, true) + "\n")

func _part(sk: Skeleton3D, p: BodyMap.Part) -> Array:
	var box := p.box
	return [sk.get_bone_name(p.bone), sk.get_bone_name(p.parent) if p.parent >= 0 else "",
		box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z]
