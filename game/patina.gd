extends RefCounted

# A small set of seamless, mipmapped textures shared by all the regions.
# World projection gives the same grain size to a metre of stairs and a wall.
enum { CERAMIC, BRONZE, WOOD }
static var finishes := {}

static func _texture(noise: FastNoiseLite, ramp: Gradient) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.color_ramp = ramp
	tex.noise = noise
	return tex

static func _bake(kind: int) -> Array:
	var noise := FastNoiseLite.new()
	noise.seed = 781+kind
	noise.frequency = [.021,.034,.016][kind]
	noise.fractal_octaves = 6
	noise.fractal_gain = .56
	noise.fractal_lacunarity = 2.13
	if kind == WOOD:
		noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 19.0
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0,.26,.36,.57,.81,1.0])
	match kind:
		BRONZE:
			# Turquoise oxidation settles in deep pits.
			tint.colors = PackedColorArray([Color("3fbac5"),Color("78adb1"),Color("dcba93"),Color("fff6e2"),Color.WHITE,Color("dbba95")])
		WOOD:
			tint.colors = PackedColorArray([Color("aa724e"),Color("d49c78"),Color("facc9f"),Color("fff3d8"),Color("f6d8b8"),Color("b78769")])
		_:
			tint.colors = PackedColorArray([Color("78878a"),Color("b3c2bf"),Color("e4e7de"),Color("fafbf7"),Color.WHITE,Color("d9dedf")])
	var spec := Gradient.new()
	spec.offsets = PackedFloat32Array([0,.31,.6,1])
	spec.colors = PackedColorArray([Color.WHITE,Color("dbdbdb"),Color("787878"),Color("bbbbbb")])
	var relief := _texture(noise,null)
	relief.as_normal_map = true
	relief.bump_strength = 3.0
	return [_texture(noise,tint), _texture(noise,spec),relief]

static func apply(mat: StandardMaterial3D, kind := CERAMIC) -> void:
	if not finishes.has(kind):
		finishes[kind] = _bake(kind)
	var maps: Array = finishes[kind]
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 6.0
	mat.uv1_scale = Vector3(.7,.13,.7) if kind == WOOD else Vector3.ONE*(.48 if kind == BRONZE else .205)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = maps[0]
	mat.roughness_texture = maps[1]
	mat.roughness = minf(1.0,mat.roughness*1.43)
	mat.normal_enabled = true
	mat.normal_texture = maps[2]
	mat.normal_scale = .44 if kind == BRONZE else .63
