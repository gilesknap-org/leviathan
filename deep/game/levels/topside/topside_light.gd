class_name TopsideLight extends Node3D
# Sunrise, sky, sea and the skin of the island: everything here that the shared world does not have.

const HERE := "res://levels/topside/"
const TEX := "res://world/textures/"
## Degrees north of due east, and above the sea: as she lies when you wake, and after she has turned to look at the sun.
const DAWN := Vector2(-20.0, 11.0)
const TURNED := Vector2(10.0, 17.0)
const SEA := -2.6

var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var ground: ShaderMaterial
var sea: ShaderMaterial
var water: MeshInstance3D
var meadow: TopsideMeadow
## 0 as you wake, 1 when the lens has turned her.
var turned := 0.0: set = set_turned
var _high: Texture2D
var _paint: Texture2D

func setup(level: Node3D) -> void:
	_high = load(HERE + "ground_h.res")
	_paint = load(HERE + "ground_m.res")
	_light(level)
	_dress_ground(level)
	_fill_sea()
	meadow = TopsideMeadow.new()
	add_child(meadow)
	meadow.grow(_high, _paint)
	set_turned(turned)

func paint_image() -> Image:
	return _paint.get_image()

static func towards_sun(angles: Vector2) -> Vector3:
	var a := deg_to_rad(angles.x)
	var e := deg_to_rad(angles.y)
	return Vector3(cos(a) * cos(e), sin(e), -sin(a) * cos(e))

func set_turned(value: float) -> void:
	turned = value
	if not sun:
		return
	var to := towards_sun(DAWN.lerp(TURNED, value))
	sun.basis = Basis.looking_at(-to)
	sun.light_color = Color("ffc98c").lerp(Color("ffdfb4"), value)
	sun.light_energy = lerpf(2.5, 2.9, value)
	sky.set_shader_parameter(&"sun", to)

func _light(level: Node3D) -> void:
	var moon := level.find_child("Moon", true, false)
	if moon:
		moon.free()
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.add_to_group(&"sun")
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 230.0
	sun.directional_shadow_split_1 = 0.055
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = false
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_normal_bias = 1.6
	sun.shadow_bias = 0.06
	sun.light_volumetric_fog_energy = 1.3
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	# The open sky at her back: the west side lies in her own shadow until she turns, and must not lie in the dark
	var open := DirectionalLight3D.new()
	open.name = "OpenSky"
	open.light_color = Color("a8c2f0")
	open.light_energy = 1.05
	open.light_specular = 0.15
	open.light_volumetric_fog_energy = 0.0
	open.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	open.basis = Basis.looking_at(-Vector3(-0.75, 0.62, 0.25).normalized())
	add_child(open)
	sky = ShaderMaterial.new()
	sky.shader = load(HERE + "shaders/sky.gdshader")
	sky.set_shader_parameter(&"noise", load(TEX + "noise/noise.webp"))
	var dome := Sky.new()
	dome.sky_material = sky
	dome.radiance_size = Sky.RADIANCE_SIZE_128
	dome.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = dome
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 5.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.16
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0011
	env.fog_light_color = Color("d9b79a")
	env.fog_light_energy = 0.85
	env.fog_sun_scatter = 0.22
	env.fog_aerial_perspective = 0.92
	env.fog_sky_affect = 0.0
	env.fog_height = 3.0
	env.fog_height_density = 0.010
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.2
	env.ssao_light_affect = 0.1
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 1.16
	for world: WorldEnvironment in level.find_children("*", "WorldEnvironment", true, false):
		world.environment = env
	# The shared mist and the cave dust stay below
	for mist: FogVolume in level.find_children("*", "FogVolume", true, false):
		mist.queue_free()

func _told(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "shaders/%s.gdshader" % shader)
	m.set_shader_parameter(&"noise", load(TEX + "noise/noise.webp"))
	m.set_shader_parameter(&"ground_h", _high)
	m.set_shader_parameter(&"ground_m", _paint)
	return m

func _dress_ground(level: Node3D) -> void:
	# The same scanned stone as below, in this morning's colours
	ground = WorldMaterials.rock({ground_h = _high, ground_m = _paint, wall_tint = "d8d0c4", band_tint = "dcc8ac", brightness = 0.95}, HERE + "shaders/ground.gdshader")
	ground.set_shader_parameter(&"earth_albedo", load(TEX + "rock_ground/albedo.webp"))
	ground.set_shader_parameter(&"earth_nrh", load(TEX + "rock_ground/nrh.webp"))
	for chunk: MeshInstance3D in level.get_node("Rock").find_children("Chunk*", "MeshInstance3D", true, false):
		chunk.material_override = ground
		chunk.extra_cull_margin = 1.5
		chunk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	_warm(level)
	_bleach(level)

## The scanned boulders come from a desert and are red: here they lie under cliffs of pale gold.
func _warm(level: Node3D) -> void:
	var warm := {}
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = node.mesh if node is MeshInstance3D else node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else null
		if not mesh or mesh.get_surface_count() != 1 or not mesh.surface_get_material(0) is ShaderMaterial:
			continue
		var from: ShaderMaterial = mesh.surface_get_material(0)
		if not from.resource_path.get_file().begins_with("scan_boulder"):
			continue
		if not warm.has(from):
			warm[from] = from.duplicate()
			warm[from].set_shader_parameter(&"tint", Color("d8d0c0"))
			warm[from].set_shader_parameter(&"colour", 0.3)
			warm[from].set_shader_parameter(&"brightness", 1.1)
		node.material_override = warm[from]

## Sun and rain have worn these walls evenly: the stains that suit a corridor show from afar as level rows of blots.
func _bleach(level: Node3D) -> void:
	var plain := {}
	for node: MeshInstance3D in level.get_node("Geo").find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count() if node.mesh else 0:
			var from := node.mesh.surface_get_material(i) as ShaderMaterial
			if not from or not from.resource_path.get_file().begins_with("paint_"):
				continue
			if not plain.has(from):
				plain[from] = from.duplicate()
				plain[from].set_shader_parameter(&"grime", 0.35)
				plain[from].set_shader_parameter(&"chips", 0.08)
				plain[from].set_shader_parameter(&"streaks", 0.8)
			node.set_surface_override_material(i, plain[from])

func _fill_sea() -> void:
	sea = _told("sea")
	sea.set_shader_parameter(&"ripples", load(TEX + "noise/water.webp"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SPOKES := 220
	var rings: Array[float] = []
	var r := 30.0
	while r < 5200.0:
		rings.append(r)
		r += maxf(3.5, (r - 200.0) * 0.16)
	for ring in rings:
		for i in SPOKES + 1:
			var a := TAU * i / SPOKES
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cos(a) * ring, 0, sin(a) * ring * 1.15))
	for j in rings.size() - 1:
		for i in SPOKES:
			var a := j * (SPOKES + 1) + i
			var b := a + SPOKES + 1
			for k: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(k)
	water = MeshInstance3D.new()
	water.name = "Sea"
	water.mesh = st.commit()
	water.material_override = sea
	water.position.y = SEA
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.extra_cull_margin = 2.0
	add_child(water)

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		cam.far = 5000.0
	# She breathes in, and the shore goes down
	water.position.y = SEA - 0.22 * WorldFx.breath
	sky.set_shader_parameter(&"clock", floorf(Time.get_ticks_msec() / 1000.0 * 30.0) / 30.0 * 0.0016)
	RenderingServer.global_shader_parameter_set(&"gloom", Vector3.ONE * 0.6)
