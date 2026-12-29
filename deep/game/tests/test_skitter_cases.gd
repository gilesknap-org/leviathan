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
			["heights", "FightArcade", 2, 3, "half"],
			["l4_fever", "Welcome", 1, 5, "bellows"],
			["l4_fever", "Welcome", 2, 5, "bellows"],
			["l4_fever", "Hold", 1, 7, "bellows"],
			["l4_fever", "Hold", 2, 6, "bellows"],
			["l4_fever", "Hold", 3, 7, "bellows"],
			["garden", "Defend", 1, 5, "kiln"],
			["garden", "Defend", 2, 4, "kiln"],
			["garden", "Defend", 3, 6, "kiln"]]:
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
	var images := {}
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
				if not mat or mat.resource_name not in ["skitter", "case_shared"]:
					bad.append("unexpected material on " + e.model.look_name())
					continue
				var maps := [&"base_map", &"normal_map", &"orm"]
				if mat.resource_name == "skitter":
					maps.append_array([&"living", &"glowing"])
				for channel: StringName in maps:
					var key := "%s/%s" % [mat.resource_name, channel]
					var image := mat.get_shader_parameter(channel) as Texture2D
					if not image:
						bad.append("missing %s on %s" % [key, e.model.look_name()])
					elif images.get_or_add(key, image) != image:
						bad.append("copied " + key)
		e.free()
	if images.size() != 8:
		bad.append("incomplete shell catalogue")
	return bad
