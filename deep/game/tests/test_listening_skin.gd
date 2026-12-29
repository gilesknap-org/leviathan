extends Node
# LATER. The host chooses exactly two listening leaves and one capiz shield.
const Looks := preload("res://enemies/creature_looks.gd")

func run() -> Array[String]:
	var bad: Array[String] = []
	for id in ["stalker","warden"]:
		var raw: Node = load("res://models/creatures/%s.glb" % id).instantiate()
		for mesh: MeshInstance3D in raw.find_children("*","MeshInstance3D",true,false):
			if String(mesh.name).begins_with("body__") and mesh.visible:
				bad.append("unselected insert on bare scene " + mesh.name)
		raw.free()
	var stalker := Stalker.new()
	stalker.model.look = -1
	add_child(stalker)
	stalker.set_physics_process(false)
	var listener := stalker.model
	var core := listener.skin_mesh("body")
	var folds := listener.skin_mesh("folds")
	var fan := listener.skin_mesh("body__ear__choir")
	var left := listener.skin_mesh("body__sand__left")
	var right := listener.skin_mesh("body__sand__right")
	if not (core and folds and fan and left and right and listener.skin_mesh("sleeves")):
		bad.append("missing listening leaf or hand")
	else:
		if fan.visible or not folds.visible or left.visible or right.visible:
			bad.append("unnamed stalker has choir leaves")
		for pair in [["Play/Nave/Stalker0","fifth"], ["Play/LoftFight/Stalker0","fifth_loft"],
				["Play/Nave/Stalker1","plain"], ["Play/Finale/InWest","plain"]]:
			var label := Looks.label(stalker.id, Looks.choose(stalker.id, "l3_cisterns", pair[0]))
			listener.receive_look(label)
			if label != pair[1] or fan.visible == folds.visible or folds.visible != (label=="plain") \
					or left.visible != (label=="fifth_loft") or right.visible != (label=="fifth") \
					or core != listener.skin_mesh("body") or not core.visible:
				bad.append("wrong folded leaves or sand at " + pair[0])
		if listener.info.listen.flare != 0.78 or listener.info.attack_a.contacts != [0.44,0.82] \
				or listener.info.attack_b.contact != 1.14 or listener.info.weak_bones != ["gut"]:
			bad.append("stalker tell, double cut or weak point changed")
	stalker.free()

	var warden := Warden.new()
	warden.model.look = -1
	add_child(warden)
	warden.set_physics_process(false)
	var keeper := warden.model
	var gland := keeper.skin_mesh("glands")
	var edge := keeper.skin_mesh("skirt")
	var ground := keeper.skin_mesh("body__wear__ground")
	if not (gland and edge and ground and keeper.skin_mesh("vault")):
		bad.append("missing shield, gland or skirt")
	else:
		if not edge.visible or ground.visible:
			bad.append("unnamed warden has a filed edge")
		# Exercise the same material swap in the headless runner.
		if keeper._silent:
			keeper._silent = false
			keeper._own_light()
		var vault := keeper.skin_mesh("vault")
		var source := vault.get_active_material(0) as ShaderMaterial
		var glow := (gland.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"glowing") as Texture2D
		for pair in [["Play/Ribs/Warden0","window"], ["Play/Keeper/Warden0","pearl"],
				["Play/Ribs/Warden1","pearl"], ["Play/Finale/InEast","pearl"]]:
			var label := Looks.label(warden.id, Looks.choose(warden.id, "l3_cisterns", pair[0]))
			keeper.receive_look(label)
			if label != pair[1] or edge.visible == ground.visible or ground.visible != (label=="window") \
					or gland != keeper.skin_mesh("glands") or not keeper.info.flow_uv2:
				bad.append("wrong warden shield or gland at " + pair[0])
			var shield := vault.get_active_material(0) as ShaderMaterial
			var rear := gland.get_active_material(0) as ShaderMaterial
			var expected := "warden_window" if label=="window" else "warden_shell"
			if not shield or shield.resource_name!=expected or not shield.get_shader_parameter(&"mapped") \
					or shield.shader!=source.shader or shield.get_shader_parameter(&"normal_map")!=source.get_shader_parameter(&"normal_map") \
					or shield.get_shader_parameter(&"energy")!=source.get_shader_parameter(&"energy") \
					or not shield.next_pass or (ground if label=="window" else edge).get_active_material(0)!=shield:
				bad.append("wrong shell material at " + pair[0])
			if rear.get_shader_parameter(&"glowing")!=glow or keeper.skin_mesh("body").get_active_material(0)!=rear:
				bad.append("face or gland light changed at " + pair[0])
	warden.free()
	return bad
