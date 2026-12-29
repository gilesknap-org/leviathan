extends "res://tests/test_foreman_hook.gd"
# Haldie is a rigid puppet. The usual skeletal rig measurements do not cover him.

func run() -> Array[String]:
	await open_arena()
	var h := HeightsHaldie.new()
	arena.add_child(h)
	h.set_physics_process(false)
	var puppet := h.puppet()
	var boxes := puppet.hitboxes
	check(boxes.size() == 3, "unexpected hitbox count")
	var refs := [[&"body", Vector3(0,0.85,0), 0.98, 1.0], [&"armour", Vector3(0,2.5,0), 0.6, 0.6],
		[&"weak", Vector3(0,0.9,0.9), 0.46, 2.0]]
	for i in refs.size():
		var b := boxes[i]
		var shape := (b.get_child(0) as CollisionShape3D).shape as SphereShape3D
		check(b.get_parent() == puppet.torso and b.position == refs[i][1], "offset %d" % i)
		check(b.part == refs[i][0] and b.multiplier == refs[i][3], "damage %d" % i)
		check(shape != null and is_equal_approx(shape.radius, refs[i][2]), "shape %d" % i)
	check(puppet.hatch.position == Vector3(-0.43,0.9,1.02), "hinge")
	check(puppet.core.position == Vector3(0,0.9,0.86), "engine")
	var mesh_count := 0
	var triangles := 0
	for m: MeshInstance3D in puppet.root.find_children("*", "MeshInstance3D", true, false):
		check(m.mesh.get_surface_count() == 1 and m.material_override is ShaderMaterial, "missing finish")
		mesh_count += 1
		triangles += m.mesh.surface_get_array_index_len(0) / 3
	check(mesh_count == 23 and triangles <= 120000, "got %s meshes, %s triangles" % [mesh_count,triangles])
	print("HALDIE total ",triangles," triangles, ",mesh_count," surfaces")
	for phase in [1,2,3,1]:
		h.phase = phase
		h.open = 1.0
		puppet._advance(0.012)
		check(not puppet.core.visible, "engine drawn before door moved")
		puppet._advance(0.002)
		check(puppet.core.visible, "engine still hidden")
		for tick in 60:
			puppet._advance(1.0 / 60.0)
		check(is_equal_approx(puppet.hatch.rotation.y,-2.2), "door did not clear engine")
		h.open = 0.0
		puppet._advance(0.7)
		check(not puppet.core.visible and absf(puppet.hatch.rotation.y) < 0.001, "shut")
		check(puppet.broken == [0.0,0.45,1.0][phase-1], "wrong wear state")
	var copy := preload("res://levels/induction/haldie.gd").new()
	arena.add_child(copy)
	check(copy._torso.get_child(0).mesh == puppet.torso.get_child(0).mesh, "induction has a different drum")
	check(copy.find_children("*","MeshInstance3D",true,false).size() == mesh_count - 2, "missing induction parts")
	await close_arena()
	return bad
