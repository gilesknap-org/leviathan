extends SceneTree
# Writes this level's own materials: run.sh headless --script res://levels/l5_engine/materials.gd

const HERE := "res://levels/l5_engine/"
const DIR := HERE + "materials/"
const SIGNS := HERE + "textures/signs/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# The world's scanned stone in this level's colours, under this level's own skins
	var rock := WorldMaterials.rock({wall_tint = "b49a94", band_tint = "cda48c", ground_tint = "b09c94", brightness = 0.95, relief = 1.3, breathe = 0.09}, HERE + "engine_rock.gdshader")
	for unused: String in ["pebble_albedo", "pebble_nrh"]:
		rock.set_shader_parameter(unused, null)
	ResourceSaver.save(rock, DIR + "engine_rock.tres")
	var flesh := {noise = _tex("noise/noise.webp"), albedo_map = _tex("flesh/albedo.webp"), nrh_map = _tex("flesh/nrh.webp")}
	_save("heart", "heart.gdshader", flesh)
	_save("infection", "heart.gdshader", flesh.merged({squeeze = 0.12}))
	_save("leaf", "../../world/shaders/flesh.gdshader", flesh.merged({tint = Color("a04a44"), albedo_mix = 1.0, scale = 0.7, translucency = 0.9, glow = Color("ff4a24"), glow_energy = 0.35, swell = 0.05, roughness = 0.3}))
	_save("hide", "hide.gdshader", {noise = _tex("noise/noise.webp"), albedo_map = _tex("rock_strata/albedo.webp"), nrh_map = _tex("rock_strata/nrh.webp")})
	_save("rib", "rib.gdshader", {noise = _tex("noise/noise.webp"), nrh_map = _tex("rock_strata/nrh.webp")})
	_glow("eye", Color("301804"), Color("ffb040"), 2.2)
	_glow("feed", Color("7a2a06"), Color("ff7a1c"), 2.6)
	_glow("feed_off", Color("14222a"), Color("2a6a8a"), 0.25)
	_save("grass", "grass.gdshader", {})
	# The kit's grey stones: the Engine's brown inside, the ground's grey-green on the shore
	for k: String in ["b", "c", "d", "e"]:
		ResourceSaver.save(WorldMaterials.scan("scan_boulder_" + k, {tint = Color("a89a92"), colour = 0.25, brightness = 0.85}), DIR + "stone_%s.tres" % k)
		ResourceSaver.save(WorldMaterials.scan("scan_boulder_" + k, {tint = Color("8d9a8c"), colour = 0.12, brightness = 0.95}), DIR + "shore_%s.tres" % k)
	# The scanned wall, in the colour of the rock round it
	ResourceSaver.save(WorldMaterials.scan("scan_namaqualand_cliff_01", {tint = Color("c09c88"), colour = 0.45, brightness = 0.95}), DIR + "scan_yard.tres")
	for g: Array in [["teal", "16504c", "28e6c0", 1.3], ["coral", "7a3028", "ff6a4a", 1.3], ["gold", "6e4c1c", "ffc050", 1.2], ["violet", "38255c", "a070ff", 1.5], ["rose", "8a4a54", "ff90a0", 0.9]]:
		_save("g_" + str(g[0]), "grown.gdshader", {noise = _tex("noise/noise.webp"), base = Color(str(g[1])), light = Color(str(g[2])), energy = float(g[3])})
	for file in DirAccess.get_files_at(SIGNS):
		if file.ends_with(".webp"):
			var s := StandardMaterial3D.new()
			s.albedo_texture = load(SIGNS + file)
			s.roughness = 0.5
			ResourceSaver.save(s, DIR + file.get_basename() + ".tres")
	quit()

func _tex(path: String) -> Texture2D:
	return load("res://world/textures/" + path)

func _save(id: String, shader: String, values: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + shader)
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	ResourceSaver.save(m, DIR + id + ".tres")

func _glow(id: String, base: Color, light: Color, energy: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = light
	m.emission_energy_multiplier = energy
	ResourceSaver.save(m, DIR + id + ".tres")
