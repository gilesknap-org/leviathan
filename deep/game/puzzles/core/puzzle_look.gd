class_name PuzzleLook
# Materials shared by the quiet puzzles. World materials come from WorldMaterials; these are the extra ones.

const YELLOW := Color("ffc04a")

static var _cache := {}

## The warm rim on what the hand could take.
static func rim() -> ShaderMaterial:
	if not _cache.has("rim"):
		var m := ShaderMaterial.new()
		m.shader = load("res://puzzles/core/rim.gdshader")
		_cache.rim = m
	return _cache.rim

static func world(id: String) -> Material:
	return WorldMaterials.find(id)

## The same wall, but somebody has gone on wiping it down.
static func kept(id: String) -> Material:
	var key := "kept/" + id
	if not _cache.has(key):
		var m: Material = WorldMaterials.find(id)
		if m is ShaderMaterial:
			m = m.duplicate()
			(m as ShaderMaterial).set_shader_parameter(&"streaks", 0.22)
			(m as ShaderMaterial).set_shader_parameter(&"grime", 0.6)
			if id == "old_stone":
				# Cut and dressed, so the tops are the same stone as the sides and not loose ground.
				for map: String in ["albedo", "nrh"]:
					(m as ShaderMaterial).set_shader_parameter("ground_" + map, load("res://world/textures/rock_strata/%s.webp" % map))
		_cache[key] = m
	return _cache[key]

## Something green that is never one green: moss, turf, dyed felt. `scale` is patches to the metre.
static func green(low: Color, high: Color, scale := 0.42) -> StandardMaterial3D:
	var key := "green%s%s%s" % [low.to_html(), high.to_html(), scale]
	if not _cache.has(key):
		var noise := FastNoiseLite.new()
		noise.frequency = 0.011
		noise.fractal_octaves = 5
		var tones := Gradient.new()
		tones.offsets = PackedFloat32Array([0.2, 0.8])
		tones.colors = PackedColorArray([low, high])
		var cloth := NoiseTexture2D.new()
		cloth.width = 512
		cloth.height = 512
		cloth.seamless = true
		cloth.noise = noise
		cloth.color_ramp = tones
		cloth.generate_mipmaps = true
		var m := StandardMaterial3D.new()
		m.albedo_texture = cloth
		m.roughness = 0.95
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		_cache[key] = m
	return _cache[key]

static func slate() -> StandardMaterial3D:
	if not _cache.has("slate"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("1b2221")
		m.roughness = 0.95
		m.metallic_specular = 0.15
		_cache.slate = m
	return _cache.slate

## Something that shines of itself.
static func glow(color: Color, energy := 2.0, own := false) -> StandardMaterial3D:
	var key := "glow/%s/%s" % [color.to_html(), energy]
	if not own and _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.5
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	if not own:
		_cache[key] = m
	return m

## Light one can see through: beams, steam in a pipe, a note in the air.
static func veil(color: Color, own := false) -> StandardMaterial3D:
	var key := "veil/" + color.to_html()
	if not own and _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.disable_receive_shadows = true
	if not own:
		_cache[key] = m
	return m

static func glass(color := Color(0.8, 0.9, 0.88, 0.16)) -> StandardMaterial3D:
	var key := "glass/" + color.to_html()
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = color
		m.roughness = 0.05
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache[key] = m
	return _cache[key]

## A picture from res://puzzles/pictures, matt like paper. `cut` for torn edges.
static func picture(id: String, cut := false) -> StandardMaterial3D:
	var key := "picture/" + id
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		var path := "res://puzzles/pictures/%s.webp" % id
		if ResourceLoader.exists(path):
			m.albedo_texture = load(path)
		else:
			m.albedo_color = Color("cfc2a0")
		m.roughness = 0.92
		m.metallic_specular = 0.2
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if cut:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		_cache[key] = m
	return _cache[key]
