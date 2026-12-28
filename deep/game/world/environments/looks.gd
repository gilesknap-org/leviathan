class_name WorldLook
# Environment presets, one per mood. Levels name a preset; WorldFx eases between them by place.

const PRESETS := {
	# Night storm on the shore: cold, open, readable by moon and floodlights
	storm = {sky = true, ambient = "33475a", ambient_energy = 2.29, sky_share = 0.35, fog = "141d26", fog_density = 0.0055, volume = 0.011, volume_color = "8fa8bd",
		exposure = 1.42, contrast = 1.06, saturation = 0.92, shadows = "0a1220", lights = "f4f6ff", sdfgi = 1.0},
	# Station on emergency power: near black, warm pools
	station = {ambient = "2a3438", ambient_energy = 2.05, fog = "141a1d", fog_density = 0.006, volume = 0.016, volume_color = "9a9c98",
		exposure = 1.56, contrast = 1.08, saturation = 0.96, shadows = "070d12", lights = "fff6e8", sdfgi = 1.25},
	# The canteen before that: a high dark roof, daylight down the middle, and lamps that keep to their own corners
	station_hall = {ambient = "253038", ambient_energy = 1.45, fog = "10171b", fog_density = 0.006, volume = 0.016, volume_color = "929aa0",
		exposure = 1.56, contrast = 1.10, saturation = 0.98, shadows = "060c12", lights = "fff6e8", sdfgi = 1.1},
	# The same rooms with the power back
	station_lit = {ambient = "39433f", ambient_energy = 1.9, fog = "1c201c", fog_density = 0.004, volume = 0.014, volume_color = "b0aea0",
		exposure = 1.35, contrast = 1.05, saturation = 1.02, shadows = "0a1010", lights = "fffaf0", sdfgi = 1.2},
	# Olwen's canteen: out of the rain, lamplight on wood and cream paint
	kettle = {ambient = "64503c", ambient_energy = 1.15, fog = "2c1f14", fog_density = 0.002, volume = 0.016, volume_color = "d8b48c",
		exposure = 1.42, contrast = 1.07, saturation = 1.0, shadows = "120c08", lights = "fff6e6", sdfgi = 1.3},
	# The same on the first visit: hardly anything comes back from the walls, so that the ceiling is dark between the lamps
	kettle_low = {ambient = "54524c", ambient_energy = 0.9, fog = "2c1f14", fog_density = 0.002, volume = 0.016, volume_color = "d8b48c",
		exposure = 1.42, contrast = 1.07, saturation = 1.0, shadows = "0c0c0e", lights = "fff6e6", sdfgi = 0.4},
	flooded = {ambient = "1c3a3a", ambient_energy = 2.3, fog = "0c1e1c", fog_density = 0.011, volume = 0.035, volume_color = "86a8a0",
		exposure = 1.51, contrast = 1.08, saturation = 0.95, shadows = "04100f", lights = "f2fff6", sdfgi = 1.3},
	cave = {ambient = "333f48", ambient_energy = 2.5, fog = "1a232b", fog_density = 0.011, volume = 0.021, volume_color = "9aa0a8",
		exposure = 1.55, contrast = 1.06, saturation = 1.02, shadows = "080a14", lights = "fff4e4", sdfgi = 1.4},
	workings = {ambient = "47352c", ambient_energy = 2.35, fog = "2a1812", fog_density = 0.01, volume = 0.024, volume_color = "b08a70",
		exposure = 1.55, contrast = 1.08, saturation = 1.05, shadows = "10080c", lights = "fff0dc", sdfgi = 1.35},
	cistern = {ambient = "1c3e4c", ambient_energy = 2.4, fog = "0a2430", fog_density = 0.0105, volume = 0.023, volume_color = "70a8b8",
		exposure = 1.55, contrast = 1.05, saturation = 1.12, shadows = "020a18", lights = "eefcff", sdfgi = 1.5},
	fever = {ambient = "4a2a30", ambient_energy = 2.4, fog = "301620", fog_density = 0.013, volume = 0.032, volume_color = "d08a90",
		exposure = 1.42, contrast = 1.05, saturation = 1.10, shadows = "120614", lights = "fff2ea", sdfgi = 1.4},
	# The heart's chamber: cold and dark round the one warm thing in it, but clear enough to see her from the far wall
	engine = {ambient = "3a4450", ambient_energy = 2.5, fog = "1c1a24", fog_density = 0.0045, volume = 0.0095, volume_color = "9096a6",
		exposure = 1.6, contrast = 1.06, saturation = 1.05, shadows = "0a0812", lights = "fff2e2", sdfgi = 1.5},
}

static func make(preset: String) -> Environment:
	var e := Environment.new()
	var p: Dictionary = PRESETS[preset]
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if p.get("sky", false):
		add_sky(e)
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.sdfgi_enabled = true
	e.sdfgi_use_occlusion = true
	e.sdfgi_cascades = 5
	e.sdfgi_min_cell_size = 0.25
	e.sdfgi_bounce_feedback = 0.45
	e.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	e.sdfgi_read_sky_light = false
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_sky_affect = 0.0
	e.fog_light_energy = 1.0
	e.volumetric_fog_enabled = true
	e.volumetric_fog_length = 56.0
	e.volumetric_fog_detail_spread = 1.6
	e.volumetric_fog_anisotropy = 0.45
	e.volumetric_fog_ambient_inject = 0.05
	e.volumetric_fog_gi_inject = 0.35
	e.volumetric_fog_temporal_reprojection_enabled = true
	e.volumetric_fog_temporal_reprojection_amount = 0.92
	e.ssao_enabled = true
	e.ssao_radius = 1.1
	e.ssao_intensity = 2.2
	e.ssao_power = 1.5
	e.ssao_light_affect = 0.30
	e.ssil_enabled = true
	e.ssil_radius = 4.0
	e.ssil_intensity = 0.9
	e.ssr_enabled = true
	e.ssr_max_steps = 48
	e.ssr_fade_in = 0.15
	e.ssr_fade_out = 2.0
	e.ssr_depth_tolerance = 0.35
	e.glow_enabled = true
	e.glow_normalized = false
	e.glow_intensity = 0.75
	e.glow_strength = 1.05
	e.glow_bloom = 0.03
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if false else Environment.GLOW_BLEND_MODE_SCREEN
	e.glow_hdr_threshold = 1.1
	e.glow_hdr_scale = 1.6
	e.adjustment_enabled = true
	blend(e, p, p, 1.0)
	return e

static func add_sky(e: Environment) -> void:
	var sky := Sky.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://world/shaders/storm_sky.gdshader")
	m.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	e.sky = sky
	e.background_mode = Environment.BG_SKY

## Eases every number between two presets, in place.
static func blend(e: Environment, a: Dictionary, b: Dictionary, t: float) -> void:
	var num := func(k: String) -> float: return lerpf(a.get(k, 0.0), b.get(k, 0.0), t)
	var col := func(k: String) -> Color: return Color(a[k]).lerp(Color(b[k]), t)
	e.ambient_light_color = col.call("ambient")
	e.ambient_light_energy = num.call("ambient_energy")
	e.ambient_light_sky_contribution = num.call("sky_share")
	e.fog_light_color = col.call("fog")
	e.fog_density = num.call("fog_density")
	# The rest of it is WorldFx's drifting mist
	e.volumetric_fog_density = num.call("volume") * 0.45
	e.volumetric_fog_albedo = col.call("volume_color")
	e.tonemap_exposure = num.call("exposure")
	e.adjustment_contrast = num.call("contrast")
	e.adjustment_saturation = num.call("saturation")
	e.sdfgi_energy = num.call("sdfgi")
	e.adjustment_color_correction = _grade(col.call("shadows"), col.call("lights"), e.adjustment_color_correction)

## Split-toning as a one-dimensional LUT: shadows drift to one colour, lights to another.
static func _grade(shadow: Color, light: Color, reuse: Texture) -> GradientTexture1D:
	var g := reuse as GradientTexture1D
	if not g:
		g = GradientTexture1D.new()
		g.width = 256
		g.gradient = Gradient.new()
		g.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	g.gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.6, 1.0])
	var lift := shadow * 0.35
	g.gradient.colors = PackedColorArray([Color(lift.r * 0.5, lift.g * 0.5, lift.b * 0.5), Color(0.20 + shadow.r * 0.35, 0.205 + shadow.g * 0.35, 0.21 + shadow.b * 0.35),
		Color(0.6 * light.r, 0.6 * light.g, 0.6 * light.b), light])
	return g
