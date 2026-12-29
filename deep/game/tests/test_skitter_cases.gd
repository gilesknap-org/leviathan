extends Node
# The base, fixed arrivals and host releases must remain distinct even in
# sessions with an unbounded number of boss calls.
const Looks := preload("res://enemies/creature_looks.gd")

func run() -> Array[String]:
	var bad: Array[String] = []
	for row: Array in [
			["l1_station", "TunnelFight", 2, 3, "packing"],
			["l1_station", "PumpFight", 1, 5, "packing"],
			["l1_station", "PumpFight", 2, 2, "packing"],
			["l1_station", "PumpFight", 3, 2, "packing"],
			["l1_station", "PumpFight", 4, 5, "packing"],
			["heights", "FightArcade", 1, 5, "half"],
			["heights", "FightArcade", 2, 3, "half"]]:
		for n in range(1, row[3] + 1):
			var path := "Play/%s/wave/%d/%d" % [row[1], row[2], n]
			if Looks.label(&"skitter", Looks.choose(&"skitter", row[0], path)) != row[4]:
				bad.append("wrong shell for " + path)
			if Looks.choose(&"skitter", row[0], path + "/release") >= 0:
				bad.append("release inherited " + path)
	for i in [1, 2, 2701]:
		var call_key := "Play/FightParade/extra/skitter/%d" % i
		if Looks.label(&"skitter", Looks.choose(&"skitter", &"heights", call_key)) != "half":
			bad.append("missed parade call " + call_key)
	for key: String in ["Play/CommonFight/wave/1/1", "Play/PumpFight/Skitter0", "Play/TunnelFight/wave/2/1/release"]:
		if Looks.choose(&"skitter", &"l1_station", key) >= 0:
			bad.append("changed plain animal " + key)
	var shared: Texture2D
	var cases: Texture2D
	for index in range(-1, Looks.rows(&"skitter").size()):
		var e: Enemy = load("res://enemies/skitter.tscn").instantiate()
		e.model.look = index
		add_child(e)
		# Headless enemy setup skips materials. Exercise the same assignment as the renderer.
		if e.model._silent:
			e.model._own_light()
		e.set_physics_process(false)
		var mesh := e.model.skin_mesh("skitter")
		if not mesh or not mesh.skin or mesh.mesh.get_surface_count() != (1 if index == -1 else 2):
			bad.append("missing shell " + e.model.look_name())
		else:
			for slot in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(slot) as ShaderMaterial
				var image: Texture2D = mat.get_shader_parameter(&"base_map") if mat else null
				if not image:
					bad.append("missing albedo " + e.model.look_name())
				elif mat.resource_name == "skitter":
					if shared and shared != image:
						bad.append("copied base paint")
					shared = image
				elif mat.resource_name == "case_shared":
					if cases and cases != image:
						bad.append("copied case paint")
					cases = image
				else:
					bad.append("unexpected paint " + mat.resource_name)
		e.free()
	if not shared or not cases:
		bad.append("incomplete shell catalogue")
	return bad
