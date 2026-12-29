extends RefCounted
# Preserve the original glTF textures. One material per source per creature so one
# wound update covers every surface sharing that atlas, including detachable parts.
const SKIN := preload("res://enemies/living.gdshader")

# Keep the engine's lighting path for other creatures. Compile the same
# wound and material code with the cast lamp include once for the miner.
static var _miner: Shader

static func _miner_shader() -> Shader:
	if not _miner:
		_miner = Shader.new()
		_miner.code = "#define MINER_LAMP\n" + SKIN.code
	return _miner

static func owns_shader(shader: Shader) -> bool:
	return shader == SKIN or (_miner != null and shader == _miner)

static func from_paint(paint: BaseMaterial3D, ichor: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var miner := paint.resource_name in ["host_body", "host_parasite"]
	mat.shader = _miner_shader() if miner else SKIN
	mat.set_shader_parameter(&"wounds", load("res://enemies/wound_atlas.png"))
	if miner:
		mat.set_shader_parameter(&"mineral_tile", load("res://models/creatures/miner_crust.png"))
	mat.resource_name = paint.resource_name
	var mask := "%s%s_living.png" % [EnemyModel.DIR, paint.resource_name]
	if ResourceLoader.exists(mask):
		mat.set_shader_parameter(&"living", load(mask))
		mat.set_shader_parameter(&"mapped", true)
	mat.set_shader_parameter(&"garment_dye", miner)
	if paint.resource_name == "host_body":
		mat.set_shader_parameter(&"twill", load("res://models/creatures/miner_twill.png"))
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

## Paint a whole figure that no creature owns, to have the shader made before it is needed.
static func paint(figure: Node3D) -> void:
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var old := mesh.get_active_material(i) as BaseMaterial3D
			if old and old.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				mesh.set_surface_override_material(i, from_paint(old, false))
