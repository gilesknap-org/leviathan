extends "res://tests/test_foreman_hook.gd"
# Each new body starts with all four covers, so even the empty subset goes
# through scene instantiation. The cache must work in both measurement orders.

func run() -> Array[String]:
	await open_arena()
	arena.player.invulnerable = true
	for lost in 16:
		var f: Foreman = arena.spawn(&"foreman",Vector3(0,0.05,-10),false)
		f.set_physics_process(false)
		var model := f.model
		var sk := model.skeleton
		var meshes := sk.find_children("*","MeshInstance3D",true,false)
		check(meshes.size() == 9,"expected a body, four lids and four cores")
		var total := 0
		for m: MeshInstance3D in meshes:
			for surface in m.mesh.get_surface_count():
				total += m.mesh.surface_get_array_index_len(surface)/3
		check(total <= 120000,"near triangle budget")
		check(sk.get_bone_count() == 33,"skeleton changed")
		if not lost:
			print("DUNMORE ",total," triangles")
		for j in f.plates.size():
			if lost & (1 << j):
				var key := f.plates[j]
				f.lost[key] = true
				model.detach(key,Vector3.UP)
		for j in f.plates.size():
			var plate := f.plates[j]
			var core := StringName(model.info.plates[String(plate)])
			var removed := bool(lost & (1 << j))
			var label := "%s with loss mask %s" % [plate,lost]
			check(model.skin_mesh(plate).visible != removed,label+" cover")
			check(model.skin_mesh(core).visible,label+" missing core")
			check(model.part_node(plate).collision_layer == (0 if removed else Layers.HITBOX),label+" cover hit")
			check(model.part_node(core).collision_layer == (Layers.HITBOX if removed else 0),label+" core hit")
			check(is_equal_approx(model.part_node(core).multiplier,2.2),label+" core multiplier")
		f.free()
	await close_arena()
	return bad
