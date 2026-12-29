extends RefCounted
# Preserve the original glTF textures. One material per source per creature so one
# wound update covers every surface sharing that atlas, including detachable parts.
const SKIN := preload("res://enemies/living.gdshader")

static func from_paint(paint: BaseMaterial3D, ichor: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SKIN
	mat.set_shader_parameter(&"wounds", load("res://enemies/wound_atlas.png"))
	mat.resource_name = paint.resource_name
	var mask := "%s%s_living.png" % [EnemyModel.DIR, paint.resource_name]
	if ResourceLoader.exists(mask):
		mat.set_shader_parameter(&"living", load(mask))
		mat.set_shader_parameter(&"mapped", true)
	mat.set_shader_parameter(&"garment_dye", paint.resource_name in ["host_body", "host_parasite"])
	mat.set_shader_parameter(&"workwear", paint.resource_name == "host_body")
	mat.set_shader_parameter(&"detail", float(Settings.values.quality > 0))
	mat.set_shader_parameter(&"base_map", paint.albedo_texture)
	mat.set_shader_parameter(&"tint", paint.albedo_color)
	mat.set_shader_parameter(&"orm", paint.roughness_texture)
	mat.set_shader_parameter(&"pbr", Vector3(float(paint.ao_enabled), paint.roughness, paint.metallic))
	mat.set_shader_parameter(&"normal_map", paint.normal_texture)
	mat.set_shader_parameter(&"normal_depth", paint.normal_scale if paint.normal_enabled else 0.0)
	mat.set_shader_parameter(&"ichor", ichor)
	if paint.emission_enabled:
		mat.set_shader_parameter(&"glowing", paint.emission_texture)
		mat.set_shader_parameter(&"radiance", paint.emission)
		mat.set_shader_parameter(&"energy", paint.emission_energy_multiplier)
	return mat
