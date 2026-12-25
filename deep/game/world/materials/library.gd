class_name WorldMaterials
# Every named world material. Meshes and kits only carry the name; this decides how it looks.
# Change a line, then run deep/tools/world/build.sh materials.

const DIR := "res://world/materials/"
const TEX := "res://world/textures/"
const SHADERS := "res://world/shaders/"

# station.gdshader: tint, texture set, then overrides
const STATION := {
	"paint_lower": ["4a6e6e", "scan_enamel", {}],
	"paint_upper": ["b6ac90", "scan_enamel", {}],
	"paint_cream": ["b6ac90", "scan_enamel", {}],
	"paint_mint": ["9db8a4", "scan_enamel", {}],
	"paint_green": ["35564a", "scan_enamel", {}],
	"paint_mustard": ["b07a26", "scan_enamel", {}],
	"paint_teal": ["4a6e6e", "scan_enamel", {}],
	"paint_orange": ["c05a22", "scan_enamel", {chips = 0.4}],
	"paint_red": ["8e2a20", "scan_enamel", {chips = 0.4}],
	"paint_blue": ["2a4a63", "scan_enamel", {chips = 0.5, grime = 1.2}],
	"paint_yellow": ["c98f1e", "scan_enamel", {chips = 0.45}],
	"paint_grey": ["7f8683", "scan_enamel", {}],
	"line_blue": ["2f74c0", "scan_enamel", {chips = 0.3, grime = 0.6}],
	"line_yellow": ["e0a312", "scan_enamel", {chips = 0.3, grime = 0.6}],
	"line_green": ["2f9a52", "scan_enamel", {chips = 0.3, grime = 0.6}],
	"paint_stripe": ["c4902a", "scan_enamel", {chips = 0.5}],
	"steel": ["8d9290", "metal", {metallic = 0.9, roughness = 0.42, chips = 0.0, relief = 0.35}],
	"steel_dark": ["596064", "metal", {metallic = 0.45, roughness = 0.5, chips = 0.12, relief = 0.4}],
	"steel_galv": ["8a9698", "metal", {metallic = 0.75, roughness = 0.5, chips = 0.2, grime = 1.2}],
	"copper": ["a35c38", "metal", {metallic = 0.9, roughness = 0.4, chips = 0.0}],
	"brass": ["a88443", "metal", {metallic = 0.9, roughness = 0.35, chips = 0.0, grime = 0.5, streaks = 0.0}],
	"rust": ["9a5c3c", "rust", {albedo_mix = 1.0, roughness = 0.9, wear = 0.3, relief = 1.0}],
	"floor_plate": ["5d6365", "tread", {metallic = 0.75, roughness = 0.45, scale = 1.0, relief = 1.4, chips = 0.0, wear = 0.6}],
	"render_white": ["cbc9bd", "scan_slab", {albedo_mix = 0.12, scale = 0.30, roughness = 0.82, relief = 0.55, wear = 0.35, chips = 0.10, under = "8f8b82", under_metal = 0.0, streaks = 0.45, grime = 0.9, grime_color = "6a3a20"}],
	"render_red": ["8c3024", "scan_slab", {albedo_mix = 0.12, scale = 0.30, roughness = 0.80, relief = 0.55, wear = 0.35, chips = 0.22, under = "a9a498", under_metal = 0.0, streaks = 0.45, grime = 0.9, grime_color = "4a2616"}],
	"concrete": ["b4b1ab", "scan_slab", {albedo_mix = 1.0, scale = 0.30, roughness = 0.85, relief = 1.2, wear = 0.35, chips = 0.0, under = "a09d97", under_metal = 0.0}],
	# The inside of it, where it broke: stones in grey mortar; and what is left on the floor
	"concrete_broken": ["a8a39a", "scan_pebbles", {albedo_mix = 0.75, scale = 2.6, roughness = 0.95, relief = 0.9, wear = 0.0, chips = 0.0, grime = 0.5, streaks = 0.0}],
	"grit": ["5f5c57", "scan_sand", {albedo_mix = 0.35, scale = 1.4, roughness = 0.97, relief = 1.1, wear = 0.0, chips = 0.0, grime = 0.5}],
	"lino_cream": ["a99e80", "scan_lino", {scale = 0.8, roughness = 0.42, relief = 0.35, wear = 0.3, chips = 0.0, under = "6b6453", under_metal = 0.0, rough_map = 0.35}],
	"lino_dark": ["2e3a38", "scan_lino", {scale = 0.8, roughness = 0.40, relief = 0.35, wear = 0.3, chips = 0.0, under = "6b6453", under_metal = 0.0, rough_map = 0.35}],
	"lino_green": ["4a5f52", "scan_lino", {scale = 0.8, tile = 1.0 / 3.0, grout = "1c211c", roughness = 0.42, relief = 0.35, wear = 0.3, chips = 0.0, under = "6b6453", under_metal = 0.0, rough_map = 0.35}],
	"tile_white": ["bfc4bb", "concrete", {roughness = 0.2, relief = 0.12, tile = 0.15, wear = 0.0, chips = 0.0, rough_map = 0.25}],
	"tile_green": ["31594f", "concrete", {roughness = 0.2, relief = 0.12, tile = 0.15, wear = 0.0, chips = 0.0, rough_map = 0.25}],
	"wood": ["9c7857", "scan_timber", {albedo_mix = 1.0, scale = 0.8, roughness = 0.65, wear = 0.15, chips = 0.0, grime = 0.35, under = "94775a", under_metal = 0.0}],
	"wood_dark": ["5e4837", "scan_timber", {albedo_mix = 1.0, scale = 0.8, roughness = 0.6, wear = 0.2, chips = 0.0, grime = 0.35, under = "775c40", under_metal = 0.0}],
	"wood_wet": ["6f6455", "wood", {albedo_mix = 1.0, scale = 0.7, roughness = 0.6, wear = 0.3, chips = 0.0, under = "7d7263", under_metal = 0.0, wetness = 0.55, relief = 1.0}],
	"rubber": ["1c1d1e", "concrete", {roughness = 0.75, relief = 0.2, wear = 0.0, chips = 0.0}],
	"cable_red": ["7a1e18", "concrete", {roughness = 0.5, relief = 0.1, wear = 0.0, chips = 0.0}],
	"cable_yellow": ["a87a1c", "concrete", {roughness = 0.5, relief = 0.1, wear = 0.0, chips = 0.0}],
	"plastic_orange": ["b85a1f", "concrete", {roughness = 0.42, relief = 0.1, wear = 0.1, chips = 0.0, under = "caa07a", under_metal = 0.0}],
	"plastic_beige": ["a89b7f", "concrete", {roughness = 0.5, relief = 0.1, wear = 0.1, chips = 0.0, under = "caa07a", under_metal = 0.0}],
	"glaze_teal": ["1f4f4e", "concrete", {roughness = 0.14, relief = 0.05, wear = 0.0, chips = 0.0, rough_map = 0.2}],
	"ceramic": ["c9c9bd", "concrete", {roughness = 0.14, relief = 0.05, wear = 0.0, chips = 0.0, rough_map = 0.2}],
	"fabric_white": ["a8a495", "fabric", {roughness = 0.95, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 2.0, relief = 0.8}],
	"linen": ["b3ae9d", "fabric", {roughness = 0.95, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 2.0, relief = 0.8, grime = 0.5, grime_color = "4a4030"}],
	"blanket_grey": ["4f5148", "fabric", {roughness = 0.97, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 2.0, relief = 1.1, grime = 0.5}],
	"fabric_blanket": ["7a3b30", "fabric", {roughness = 0.95, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 2.0, relief = 1.0}],
	"wool": ["766c50", "rock_rubble", {roughness = 1.0, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 1.3, relief = 0.7, rough_map = 0.1}],
	"tarp": ["3d5560", "fabric", {roughness = 0.5, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 1.0, relief = 0.5, wetness = 0.3}],
	"curtain_ward": ["8f9b8c", "fabric", {roughness = 0.92, wear = 0.0, chips = 0.0, streaks = 0.5, scale = 2.0, relief = 0.6, grime = 0.8, grime_color = "4a4232"}],
	"tarp_olive": ["4c4a30", "fabric", {roughness = 0.75, wear = 0.0, chips = 0.0, streaks = 0.0, scale = 1.0, relief = 0.6, wetness = 0.1}],
	"leather": ["4a3322", "concrete", {roughness = 0.55, wear = 0.4, chips = 0.0, under = "7a5a3c", under_metal = 0.0}],
	"rope": ["8a7450", "fabric", {roughness = 0.95, wear = 0.0, chips = 0.0, scale = 3.0}],
	"cardboard": ["8a6c48", "concrete", {roughness = 0.9, wear = 0.3, chips = 0.0, under = "a58a64", under_metal = 0.0}],
	"paper": ["b9b19a", "concrete", {roughness = 0.95, wear = 0.0, chips = 0.0, relief = 0.1, grime = 0.6}],
	"food": ["5a4a2a", "concrete", {roughness = 0.6, wear = 0.0, chips = 0.0}],
	"mirror": ["c8d0d0", "concrete", {metallic = 1.0, roughness = 0.06, relief = 0.05, wear = 0.0, chips = 0.0, rough_map = 0.1, no_colors = true}],
	"window_dark": ["0c1114", "concrete", {roughness = 0.08, relief = 0.05, wear = 0.0, chips = 0.0, rough_map = 0.2}],
	"glass_dark": ["0e1416", "concrete", {roughness = 0.07, relief = 0.05, wear = 0.0, chips = 0.0, rough_map = 0.2}],
}
# emissive.gdshader: tint, energy, picture. LightFixture sets how lit and what colour each one is.
const EMISSIVE := {
	"lamp_glass": ["ffffff", 3.6, ""],
	"lamp_off": ["30342f", 0.0, ""],
	"lamp_red": ["ff2a14", 5.0, ""],
	"lamp_green": ["30ff70", 4.0, ""],
	"lamp_amber": ["ffa030", 3.5, ""],
	"lamp_flood": ["fff0d0", 14.0, ""],
	"window_lit": ["ffb060", 1.5, "", {room = 1.0}],
	"screen": ["ffffff", 1.5, "signs/screen.webp"],
	"screen_seismic": ["ffffff", 1.6, "signs/screen_seismic.webp"],
	"screen_vending": ["ffffff", 1.2, "signs/screen_vending.webp"],
}
# flesh.gdshader
const LIVING := {
	"flesh_prop": ["c98a80", {albedo_mix = 1.0, scale = 1.4, translucency = 0.6, glow_energy = 0.05, swell = 0.012}],
	"sac": ["d8b070", {albedo_mix = 0.45, scale = 1.8, translucency = 0.9, glow = "ffb040", glow_energy = 0.35, swell = 0.02, roughness = 0.2}],
	"bone": ["cfc5b0", {albedo_mix = 0.0, scale = 0.5, relief = 0.5, translucency = 0.25, swell = 0.0, roughness = 0.5}],
	"kelp": ["2c3a22", {albedo_mix = 0.3, scale = 2.0, translucency = 0.4, swell = 0.0, roughness = 0.3}],
	"root": ["4a3428", {albedo_mix = 0.4, scale = 2.0, translucency = 0.1, swell = 0.0, roughness = 0.7}],
	"fungus_stem": ["8c9484", {albedo_mix = 0.0, translucency = 0.9, glow = "38c8a0", glow_energy = 0.02, swell = 0.0}],
}
# rock.gdshader variants, one per mood
const ROCK := {
	"rock": {},
	"rock_wet": {rain = 0.75, wet_bias = 0.15, wall_tint = "8d99a6", band_tint = "a39a8c"},
	"rock_prop": {cliff_scale = 0.21, wall_scale = 0.5, brightness = 0.95, floor_layer = 0.0},
	"old_stone": {cliff_scale = 0.21, wall_scale = 0.62, ground_scale = 0.62, brightness = 0.85, wall_tint = "a3998a", band_tint = "a88f74", ground_tint = "8d8272", contrast = 1.0, relief = 1.3, wet_bias = 0.2},
	"rock_living": {flesh_bias = 0.0, vein_energy = 0.3, breathe = 0.12},
}
# scan.gdshader: scanned pieces with pictures of their own, in textures/<name> (or <map>). Sources and licences: docs/ASSETS.md
const SCAN := {
	"scan_boulder_b": {grain = 1.0, colour = 0.6, brightness = 0.85, grime = 0.15},
	"scan_boulder_e": {grain = 1.0, grain_scale = 0.8, colour = 0.45, brightness = 0.85, grime = 0.15}, "scan_boulder_c": {grain = 1.0, grain_scale = 0.8, colour = 0.35, brightness = 0.85, grime = 0.15}, "scan_boulder_d": {grain = 1.0, colour = 0.6, brightness = 0.85, grime = 0.15},
	"scan_coastal_cliff_02": {grain = 1.0, grain_scale = 0.9, colour = 0.55, brightness = 1.2, grime = 0.2}, "scan_namaqualand_cliff_01": {grain = 1.0, grain_scale = 0.9, colour = 0.3, brightness = 1.15, grime = 0.2},
	"scan_namaqualand_cliff_02": {grain = 1.0, grain_scale = 0.9, colour = 0.3, brightness = 1.15, grime = 0.2},
	"scan_boots": {grime = 0.3, brightness = 1.2}, "scan_chair": {grime = 0.5}, "scan_desk": {grime = 0.5}, "scan_rack": {grime = 0.4}, "scan_box": {grime = 0.5}, "scan_case": {grime = 0.4},
	# The pier's boards again, dry: rough for crates, oiled for seats and counters
	"scan_board": {map = "scan_pier_planks", grime = 0.45, tint = "f2dcb8", brightness = 1.9, colour = 0.75}, "scan_seat": {map = "scan_pier_planks", grime = 0.35, tint = "f0b88c", brightness = 2.5, colour = 0.55},
	"scan_sleeper": {map = "scan_pier_planks", grime = 0.6, tint = "b09a84", brightness = 1.05, colour = 0.5},
	"scan_pier_planks": {rain = 0.75, grime = 0.3, tint = "c4a88c", depth = 1.6, soaked = 1.0, grain = 1.0, grain_along = Vector2(7.0, 10.0)}, "scan_pier_poles": {rain = 0.5, grime = 0.4},
}
# kit.gdshader: the artist's pieces, by the material names in docs/KIT.md. folder under textures, then overrides.
const KIT := {
	"mat_concrete": {adrift = true}, "mat_steel_painted_teal": {painted = true, paint = "4a6e6e"}, "mat_steel_painted_cream": {painted = true, paint = "b6ac90"},
	"mat_steel_painted_red": {painted = true, paint = "88251c"}, "mat_steel_painted_grey": {painted = true, paint = "596160"},
	"mat_steel_bare": {wear = 0.4, adrift = true}, "mat_steel_tread": {wear = 0.8}, "mat_grating": {wear = 0.6}, "mat_rust": {wear = 0.3, adrift = true}, "mat_hazard": {}, "mat_brass": {wear = 0.0},
	"mat_rubber": {wear = 0.0}, "mat_timber": {wear = 0.0}, "mat_fabric": {wear = 0.0, streaks = 0.0}, "mat_sign": {wear = 0.5}, "mat_bone": {wear = 0.0, streaks = 0.0},
	"mat_tile": {wear = 0.0, streaks = 0.0}, "mat_growth": {wear = 0.0, streaks = 0.0, wetness = 0.4}, "mat_rock": {wear = 0.0, streaks = 0.0},
	"mat_home": {wear = 0.0, streaks = 0.0}, "mat_papers": {wear = 0.0, streaks = 0.0}, "mat_crystal": {wear = 0.0, streaks = 0.0},
	"mat_lower-green": {map = "mat_steel_painted_teal", painted = true, paint = "35564a"},
	"mat_lower-mustard": {map = "mat_steel_painted_teal", painted = true, paint = "a06e22"},
	"mat_lower-orange": {map = "mat_steel_painted_teal", painted = true, paint = "a84e20"},
	"mat_upper-mint": {map = "mat_steel_painted_teal", painted = true, paint = "93ab98"},
}
# The artist's living surfaces, by the same names: shader, then overrides
const TISSUE := {
	"mat_flesh_healthy": ["tissue", {}], "mat_flesh_infected": ["tissue", {blood = "a03a10"}],
	"mat_cartilage": ["tissue", {translucency = 0.5, blood = "d8a070", swell = 0.0}],
	"mat_membrane": ["membrane", {}], "mat_thread_glow": ["thread_glow", {}],
}
const WATER := {
	"water": {},
	"sea": {shallow = "16302f", deep = "02080b", clarity = 0.9, ripple = 0.9, ripple_scale = 0.16, swell = 0.35, foam = 1.0, foam_width = 0.9, rain = 1.0, flow = Vector2(0.03, 0.05), caustic_energy = 0.0},
	"brine": {shallow = "5a0a08", deep = "150102", clarity = 3.2, foam_color = "a0584c", caustic_energy = 0.25, glow = "8a1408", glow_energy = 0.05},
	"acid": {shallow = "7a9a10", deep = "1a2a02", clarity = 4.0, foam_color = "d8e88a", foam = 1.0, caustic_energy = 0.3, glow = "9ad018", glow_energy = 0.5, ripple = 0.6},
	"tidal": {shallow = "0e3a40", deep = "010a10", clarity = 0.7, caustic_energy = 1.4},
}

static var _cache := {}

static func find(id: String) -> Material:
	if not _cache.has(id):
		var path := DIR + id + ".tres"
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
		if not _cache[id]:
			push_warning("No world material named %s" % id)
	return _cache[id]

static func names() -> Array:
	return STATION.keys() + EMISSIVE.keys() + LIVING.keys() + ROCK.keys() + SCAN.keys() + WATER.keys() + KIT.keys() + TISSUE.keys() + ["puddle", "fungus_cap", "amber", "mat_amber", "glass", "glass_green", "grate", "mesh_wire", "contact"]

static func _value(v: Variant) -> Variant:
	return Color(v) if v is String else v

static func _tex(path: String) -> Texture2D:
	return load(TEX + path)

static func _shader(file: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(file if file.begins_with("res://") else SHADERS + file)
	for key: String in params:
		m.set_shader_parameter(key, _value(params[key]))
	return m

## The scanned rock with a level's own colours: over sets any uniform of the shader. shader: a level's own, if it includes stone.gdshaderinc.
static func rock(over := {}, shader := "rock.gdshader") -> ShaderMaterial:
	return _shader(shader, {noise = _tex("noise/noise.webp"), cliff_albedo = _tex("scan_cliff/albedo.webp"), cliff_nrh = _tex("scan_cliff/nrh.webp"),
		wall_albedo = _tex("scan_rock/albedo.webp"), wall_nrh = _tex("scan_rock/nrh.webp"), grain_nrh = _tex("scan_stone/nrh.webp"),
		fines_albedo = _tex("scan_sand/albedo.webp"), fines_nrh = _tex("scan_sand/nrh.webp"),
		pebble_albedo = _tex("scan_pebbles/albedo.webp"), pebble_nrh = _tex("scan_pebbles/nrh.webp"),
		ground_albedo = _tex("rock_ground/albedo.webp"), ground_nrh = _tex("rock_ground/nrh.webp"), flesh_albedo = _tex("flesh/albedo.webp"), flesh_nrh = _tex("flesh/nrh.webp")}.merged(over, true))

## A scanned piece in a level's own colours. Save it in the level's materials as scan_<something>, so that it gets tangents.
static func scan(id: String, over := {}) -> ShaderMaterial:
	var row: Dictionary = SCAN[id].merged(over, true)
	var folder: String = row.get("map", id)
	row.erase("map")
	return _shader("scan.gdshader", {noise = _tex("noise/noise.webp"), grain_nrh = _tex("%s/nrh.webp" % ("scan_timber" if "grain_along" in row else "scan_stone")),
		albedo_map = _tex(folder + "/albedo.webp"), normal_map = _tex(folder + "/normal.webp"), arm_map = _tex(folder + "/arm.webp")}.merged(row))

## Builds one material from the tables above, or null.
static func make(id: String) -> Material:
	if STATION.has(id):
		var row: Array = STATION[id]
		var m := _shader("station.gdshader", {tint = row[0], noise = _tex("noise/noise.webp"), wear_map = _tex("scan_wear/wear.webp"), nrh_map = _tex(row[1] + "/nrh.webp")}.merged(row[2]))
		m.set_shader_parameter("albedo_map", _tex(row[1] + "/albedo.webp"))
		return m
	if EMISSIVE.has(id):
		var row: Array = EMISSIVE[id]
		var m := _shader("emissive.gdshader", {tint = row[0], energy = row[1]})
		if row[2]:
			m.set_shader_parameter("picture", _tex(row[2]))
		if row.size() > 3:
			for key: String in row[3]:
				m.set_shader_parameter(key, row[3][key])
		return m
	if LIVING.has(id):
		return _shader("flesh.gdshader", {tint = LIVING[id][0], noise = _tex("noise/noise.webp"), albedo_map = _tex("flesh/albedo.webp"), nrh_map = _tex("flesh/nrh.webp")}.merged(LIVING[id][1]))
	if ROCK.has(id):
		return rock(ROCK[id])
	if SCAN.has(id):
		return scan(id)
	if KIT.has(id):
		var row: Dictionary = KIT[id].duplicate()
		var folder: String = row.get("map", id)
		row.erase("map")
		return _shader("kit.gdshader", {noise = _tex("noise/noise.webp"), wear_map = _tex("scan_wear/wear.webp"), enamel_nrh = _tex("scan_enamel/nrh.webp"), albedo_map = _tex(folder + "/albedo.jpg"), normal_map = _tex(folder + "/normal.jpg"), orm_map = _tex(folder + "/orm.jpg")}.merged(row))
	if TISSUE.has(id):
		var row: Array = TISSUE[id]
		var maps := {albedo_map = _tex(id + "/albedo.jpg"), normal_map = _tex(id + "/normal.jpg"), orm_map = _tex(id + "/orm.jpg")}
		if row[0] != "thread_glow":
			maps.noise = _tex("noise/noise.webp")
		return _shader(row[0] + ".gdshader", maps.merged(row[1]))
	if WATER.has(id):
		return _shader("water.gdshader", {ripples = _tex("noise/water.webp"), caustics = _tex("noise/caustics.webp")}.merged(WATER[id]))
	match id:
		"contact":
			return _shader("contact.gdshader", {})
		"puddle":
			return _shader("puddle.gdshader", {ripples = _tex("noise/water.webp")})
		"fungus_cap":
			return _shader("fungus.gdshader", {noise = _tex("noise/noise.webp")})
		"amber", "mat_amber":
			return _shader("amber.gdshader", {noise = _tex("noise/noise.webp")})
		"glass", "glass_green":
			var g := StandardMaterial3D.new()
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color = Color(0.45, 0.55, 0.52, 0.13) if id == "glass" else Color(0.08, 0.22, 0.10, 0.7)
			g.roughness = 0.06
			g.metallic_specular = 0.8
			g.roughness_texture = _tex("noise/noise.webp")
			g.uv1_triplanar = true
			g.uv1_scale = Vector3.ONE * 0.4
			return g
		"grate", "mesh_wire":
			var g := StandardMaterial3D.new()
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			g.alpha_scissor_threshold = 0.4
			g.albedo_texture = _tex("noise/grate.png" if id == "grate" else "noise/wire.png")
			g.metallic = 0.8
			g.roughness = 0.5
			return g
	# Any picture in textures/signs is a material of its own
	if ResourceLoader.exists(TEX + "signs/%s.webp" % id):
		var s := StandardMaterial3D.new()
		s.albedo_texture = _tex("signs/%s.webp" % id)
		s.roughness = 0.5
		s.roughness_texture = _tex("noise/noise.webp")
		# The names over doors are read by people without a lamp
		if id.begins_with("name_"):
			s.roughness = 0.95
			s.roughness_texture = null
			s.metallic_specular = 0.2
			s.emission_enabled = true
			s.emission_texture = s.albedo_texture
			s.emission_energy_multiplier = 0.4
		return s
	return null
