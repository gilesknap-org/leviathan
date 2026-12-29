extends "res://tests/test_foreman_hook.gd"
# Every possible combination, including a surviving rear bag when the front ones regrow.

func run() -> Array[String]:
	await open_arena()
	arena.player.invulnerable = true
	for mask in 16:
		var b: Brood = arena.spawn(&"brood", Vector3(0, 0.05, -11), false)
		b.set_physics_process(false)
		b.perches = null
		b.dormant = true
		var sk := b.model.skeleton
		check(sk.get_bone_count() == 56, "joint count")
		var meshes := sk.find_children("*", "MeshInstance3D", true, false)
		check(meshes.size() == 5, "expected body plus four sacs")
		var total := 0
		for m: MeshInstance3D in meshes:
			for k in m.mesh.get_surface_count():
				total += m.mesh.surface_get_array_index_len(k) / 3
		if mask == 0:
			print("MOTHER ", total, " triangles")
		check(total <= 120000, "near triangle budget")
		for i in 4:
			var key := b._sacs[i]
			check(b.breakable_parts[key] == 48, "part health")
			if mask & (1 << i):
				b.lost[key] = true
				b.model.detach(key, Vector3.UP)
		check_bags(b, mask)
		b.phase = 2
		b._phase_started()
		check_bags(b, mask & 12)
		b.lost[b._sacs[1]] = true
		b.model.detach(b._sacs[1], Vector3.UP)
		b.phase = 3
		b._phase_started()
		check_bags(b, (mask & 12)|2)
		b.free()
	var boss: Brood = arena.spawn(&"brood", Vector3(0, 0.05, -11), false)
	boss.perches = null
	boss.set_physics_process(false)
	boss.senses.target = arena.player
	check(boss.begin(boss._birth), "birth starts")
	var hit := Hit.make(48, &"melee", arena.player, boss.aim_point(), Vector3.FORWARD)
	for j in 4:
		hit.part = boss._sacs[j]
		boss._hurt_part(hit, 48.0)
		check_bags(boss, (1 << (j + 1)) - 1)
		if j == 0:
			check(boss._attack == null and boss.state == Enemy.State.RECOVER and boss.open >= 3.0, "birth interrupted")
	check(boss.state == Enemy.State.STAGGER and is_equal_approx(boss.open, 9.0) and is_equal_approx(boss.dazed, 4.2), "last sac")
	boss.phase = 3
	boss._change = 0.0
	boss.take_hit(Hit.make(99999, &"blast", arena.player, boss.aim_point(), Vector3.FORWARD))
	check(not boss.alive and boss.state == Enemy.State.DEAD, "death on deck")
	await close_arena()
	return bad

func check_bags(b: Brood, mask: int) -> void:
	for j in 4:
		var key := b._sacs[j]
		var present := not bool(mask & (1 << j))
		var label := "%s phase %s mask %s" % [key, b.phase, mask]
		check(b.lost.has(key) != present, label + " state")
		var bone := RigHitboxes.bone_for(b.model, key)
		check(bone >= 0 and b.model.skin_mesh(key) != null, label + " mesh and joint")
		check(b.model._hider._bones.has(bone) != present, label + " bone visibility")
		check(b.model.part_node(key).collision_layer == (Layers.HITBOX if present else 0), label + " hitbox")
