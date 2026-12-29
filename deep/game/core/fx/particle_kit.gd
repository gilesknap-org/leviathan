class_name ParticleKit
# Definitions of the one-shot particle effects used by Fx.

const TEX := "res://core/fx/tex/%s.png"
# n count, life seconds, v speed range, spread degrees, g gravity, s size range (m), grow end scale,
# lead seconds already run when it is first drawn (a hit must show in its own frame, and hit-stop would hold it back),
# tex, tint start>end, add additive, stretch aligns quads to velocity, drag, box spawn half extents
# Different shell finishes share a single emitter pool. Keep these names
# in the ordinary burst packet so a guest sees the material that broke.
const SHELL := {
	&"flake_skitter": Color("915331"), &"flake_spitter": Color("b5a26a"), &"flake_host": Color("a75837"),
	&"flake_stalker": Color("865139"), &"flake_warden": Color("81725e"), &"flake_brood": Color("897150"),
	&"flake_foreman": Color("886143"),
}
const CONTACT := [&"needles", &"pale_needles", &"lint", &"flakes"]
const KINDS := {
	needles = {n = 9, life = 0.26, visible = 0.167, v = [0.58, 2.42], spread = 50, g = -9, s = [0.008, 0.022], energy = 0.87, grow = 0.4, tex = "dot", a = "8d1010", b = "41090b90", stretch = 2.54, lead = 0.023, mist = "811013"},
	pale_needles = {n = 9, life = 0.26, visible = 0.167, v = [0.58, 2.42], spread = 50, g = -9, s = [0.008, 0.022], energy = 0.83, grow = 0.4, tex = "dot", a = "c0a66a", b = "82633b90", stretch = 2.54, lead = 0.023, mist = "80723e"},
	lint = {n = 5, life = 0.32, v = [0.55, 1.65], spread = 66, g = -0.45, s = [0.095, 0.18], grow = 1.37, tex = "smoke_0", a = "e9cc9eea", energy = 1.0, soft = 0.055, b = "8a705300", drag = 2.1, lead = 0.04},
	flakes = {shard = Vector3(1.0, 1.6, 0.48), gloss = 0.49, n = 7, life = 0.32, v = [1.5, 3.7], spread = 62, g = -14.0, s = [0.013, 0.031], grow = 0.47, a = "bd8e52", b = "926c48", lead = 0.035},
	sparks = {filing = true, n = 21, life = 0.45, v = [2.1, 8.1], spread = 71, g = -18, s = [0.009, 0.019], grow = 0.13, tex = "spark", a = "fff6d9", b = "7c0903b0", add = true, stretch = 12.4, energy = 2.4, lead = 0.023, drag = 4.0},
	sparks_big = {n = 60, life = 0.9, v = [4.0, 16.0], spread = 80, g = -14, s = [0.025, 0.05], grow = 0.2, tex = "spark", a = "fff0c0", b = "ff4a08", add = true, stretch = 7.0, energy = 7.0},
	dust = {n = 9, life = 0.9, visible = 0.61, v = [0.34, 1.6], spread = 38, g = -0.32, s = [0.135, 0.28], grow = 2.3, tex = "smoke_0", a = "d4c9b6", b = "a6958100", drag = 3.2, lead = 0.068, opacity = 0.74},
	chips = {shard = Vector3(1.12, 1.33, 1.35), n = 9, life = 0.6, visible = 0.49, v = [1.3, 4.5], spread = 69, g = -16, s = [0.018, 0.043], grow = 0.78, a = "c5b9a3", b = "796c5c", lead = 0.031},
	soil = {n = 10, life = 0.7, v = [1.5, 4.5], spread = 42, g = -13, s = [0.015, 0.05], grow = 0.8, tex = "dot", a = "4a3826", b = "2f2418"},
	blades = {n = 12, life = 1.1, v = [1.2, 3.6], spread = 50, g = -6, s = [0.01, 0.018], grow = 0.8, tex = "spark", a = "7d9a48", b = "4c6630", stretch = 4.5, drag = 1.5},
	sand = {n = 16, life = 0.6, v = [1.5, 5.0], spread = 34, g = -14, s = [0.01, 0.026], grow = 0.7, tex = "dot", a = "d8c294", b = "b09a6c"},
	sand_puff = {n = 6, life = 0.8, v = [0.5, 1.8], spread = 38, g = -1.4, s = [0.14, 0.3], grow = 2.2, tex = "smoke_0", a = "cdb88870", b = "cdb88800", drag = 2.2},
	splinters = {shard = Vector3(0.83, 6.9, 0.73), n = 10, life = 0.6, visible = 0.51, v = [1.2, 4.7], spread = 58, g = -14, s = [0.008, 0.018], grow = 0.8, a = "ffdaa0", b = "ad7a4c", lead = 0.034},
	splash = {n = 23, life = 0.55, visible = 0.48, v = [1.2, 4.2], spread = 37, g = -13, s = [0.011, 0.031], grow = 0.42, tex = "dot", a = "d6f1ffac", b = "b6e2f011", stretch = 3.9, lead = 0.035},
	blood = {n = 14, life = 0.6, visible = 0.26, v = [1.1, 3.9], spread = 42, g = -14, s = [0.008, 0.028], grow = 0.25, tex = "dot", a = "9f171b", b = "3a020342", stretch = 3.2, lead = 0.025, energy = 1.0},
	splat = {n = 13, life = 0.4, visible = 0.21, v = [0.9, 3.8], spread = 63, g = -12, s = [0.006, 0.025], grow = 0.3, tex = "dot", a = "8d1114", b = "24010348", stretch = 3.5, lead = 0.028, energy = 1.0},
	splat_pale = {n = 13, life = 0.4, visible = 0.21, v = [0.9, 3.8], spread = 63, g = -12, s = [0.006, 0.025], grow = 0.3, tex = "dot", a = "b4a67af8", b = "6e644660", stretch = 3.5, lead = 0.028},
	puff = {n = 2, life = 0.22, visible = 0.16, v = [0.1, 0.5], spread = 60, g = 0.0, s = [0.095, 0.18], grow = 1.6, tex = "smoke_1", a = "8c101897", b = "60080c00", drag = 2.0, lead = 0.02, soft = 0.044},
	mist = {n = 4, life = 0.5, visible = 0.24, v = [0.4, 1.2], spread = 40, g = -1.0, s = [0.06, 0.15], grow = 1.6, tex = "smoke_1", a = "7a0b0c78", b = "4a060600", drag = 3.0, soft = 0.05},
	ichor = {n = 14, life = 0.6, visible = 0.26, v = [1.1, 3.9], spread = 42, g = -14, s = [0.008, 0.028], grow = 0.25, tex = "dot", a = "d8cfae", b = "8c846840", stretch = 3.2, lead = 0.025},
	gore = {n = 44, life = 0.9, v = [2.0, 8.0], spread = 120, g = -13, s = [0.04, 0.13], grow = 0.5, tex = "dot", a = "860a0c", b = "3a0203c0", stretch = 2.2},
	acid = {n = 30, life = 0.7, v = [1.5, 6.0], spread = 75, g = -13, s = [0.04, 0.12], grow = 0.4, tex = "dot", a = "c8f53c", b = "6f9a10a0", stretch = 2.0, energy = 1.6},
	acid_haze = {n = 8, life = 1.6, v = [0.3, 1.0], spread = 70, g = 0.4, s = [0.4, 0.9], grow = 2.2, tex = "smoke_1", a = "a8d83050", b = "a8d83000", drag = 1.5},
	steam = {n = 10, life = 1.4, v = [0.8, 2.4], spread = 26, g = 1.0, s = [0.3, 0.7], grow = 2.4, tex = "smoke_0", a = "e8eef060", b = "e8eef000", drag = 1.5},
	muzzle_smoke = {n = 6, life = 0.7, visible = 0.59, v = [0.54, 2.1], spread = 16, g = 1.31, s = [0.062, 0.129], grow = 2.86, tex = "smoke_0", a = "adb3b6", b = "88979a00", drag = 1.4, lead = 0.021, drift = 0.72, opacity = 0.21, warmth = 1.0},
	fireball = {n = 26, life = 0.65, v = [1.5, 7.0], spread = 180, g = 1.5, s = [0.7, 1.5], grow = 1.8, tex = "smoke_1", a = "ffc060e0", b = "b0280800", add = true, drag = 4.0, energy = 3.5},
	black_smoke = {n = 20, life = 2.6, v = [0.8, 3.5], spread = 180, g = 1.3, s = [0.8, 1.6], grow = 2.6, tex = "smoke_0", a = "1a171590", b = "2a262300", drag = 2.0},
	embers = {n = 34, life = 1.8, v = [1.0, 6.0], spread = 180, g = -2.5, s = [0.015, 0.035], grow = 0.3, tex = "dot", a = "ffd080", b = "ff3a0000", add = true, drag = 1.0, energy = 5.0},
	arc = {n = 10, life = 0.22, v = [2.0, 7.0], spread = 90, g = -4, s = [0.015, 0.03], grow = 0.2, tex = "spark", a = "e8f6ff", b = "4aa0ff", add = true, stretch = 7.0, energy = 7.0},
	spores = {n = 22, life = 1.6, v = [0.3, 1.6], spread = 180, g = 0.2, s = [0.02, 0.05], grow = 0.5, tex = "dot", a = "f0d8a0c0", b = "d0a06000", drag = 1.4, energy = 1.5},
}

static var _materials := {}

static func build(kind: StringName) -> GPUParticles3D:
	var k: Dictionary = KINDS[kind]
	var p := GPUParticles3D.new()
	p.amount = k.n
	p.lifetime = k.life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.preprocess = k.get("lead", 0.0)
	p.randomness = 0.4
	p.fixed_fps = 60
	p.visibility_aabb = AABB(Vector3.ONE * -6, Vector3.ONE * 12)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY if k.has("stretch") else GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	if k.has("shard"):
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	if not _materials.has(kind):
		_materials[kind] = [_process(k), _mesh(k)]
	p.process_material = _materials[kind][0]
	p.draw_pass_1 = _materials[kind][1]
	if k.has("mist"):
		if _materials[kind].size() == 2:
			_materials[kind].append(_vapour("smoke_1", k.mist, 0.92, -1.0, 9.6))
		p.draw_passes = 2
		p.draw_pass_2 = _materials[kind][2]
	return p

static func _process(k: Dictionary) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.FORWARD
	m.spread = k.spread
	m.initial_velocity_min = k.v[0]
	m.initial_velocity_max = k.v[1]
	m.gravity = Vector3(k.get("drift", 0.0), k.g, 0)
	if k.has("drift"):
		m.angular_velocity_min = -97.0
		m.angular_velocity_max = 97.0
	m.scale_min = k.s[0]
	m.scale_max = k.s[1]
	var drag: float = k.get("drag", 0.0)
	m.damping_min = drag
	m.damping_max = drag * 1.6
	if not k.has("stretch"):
		m.angle_min = -180.0
		m.angle_max = 180.0
	# Keep the original pool reuse clock. Each newly allocated emitter
	# consumes the engine RNG. Only shorten the visible part of the flight.
	var end: float = k.get("visible", k.life) / k.life
	var curve := Curve.new()
	curve.max_value = maxf(1.0, k.grow)
	curve.add_point(Vector2(0, 1))
	if end < 1.0:
		curve.add_point(Vector2(end * 0.87, k.grow))
		curve.add_point(Vector2(end, 0.0))
	else:
		curve.add_point(Vector2(1, k.grow))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	m.scale_curve = curve_tex
	var ramp := Gradient.new()
	ramp.set_color(0, Color(k.a))
	ramp.set_color(1, Color(k.b))
	ramp.set_offset(1, end)
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	m.color_ramp = ramp_tex
	return m

static func _mesh(k: Dictionary) -> Mesh:
	if k.has("shard"):
		return _fragment(k)
	if k.has("opacity"):
		return _vapour(k.tex, k.a, k.opacity, k.get("warmth", 0.0), 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(1, k.get("stretch", 1.0))
	if k.has("mist"):
		var drop := ShaderMaterial.new()
		drop.shader = preload("res://core/fx/droplet.gdshader")
		drop.set_shader_parameter(&"liquid", Color(k.mist))
		q.material = drop
		return q
	if k.has("filing"):
		var glint := ShaderMaterial.new()
		glint.shader = preload("res://core/fx/spark.gdshader")
		glint.set_shader_parameter(&"streak", load(TEX % k.tex))
		q.material = glint
		return q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX % k.tex)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if k.get("add", false):
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if k.has("energy"):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.WHITE * k.energy
		m.albedo_color.a = 1.0
	else:
		# Lit per vertex, with no normals to speak of, so gas and blood sit in the scene.
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.roughness = 1.0
		m.metallic_specular = 0.1
	if k.tex.begins_with("smoke"):
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = k.get("soft", 0.4)
	q.material = m
	return q

static func _vapour(texture: String, shade: String, opacity: float, warmth: float, size: float) -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := ShaderMaterial.new()
	m.shader = preload("res://core/fx/vapour.gdshader")
	m.set_shader_parameter(&"vapour", load(TEX % texture))
	m.set_shader_parameter(&"shade", Color(shade))
	m.set_shader_parameter(&"density", opacity)
	m.set_shader_parameter(&"warmth", warmth)
	q.material = m
	return q

static func _fragment(k: Dictionary) -> Mesh:
	var edge := PackedVector3Array([
		Vector3(-0.51, 0.17, 0), Vector3(-0.19, 0.58, 0.06), Vector3(0.10, 0.47, 0.03),
		Vector3(0.43, 0.04, -0.03), Vector3(0.29, -0.27, 0.02), Vector3(-0.08, -0.57, -0.07),
		Vector3(-0.38, -0.43, 0)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		var center := Vector3(-0.11, 0.1, 0.25) if side == 0 else Vector3(0.1, -0.08, -0.24)
		for i in edge.size():
			var next := (i + 1) % edge.size()
			st.set_uv(Vector2(0, side))
			st.add_vertex(center)
			for j: int in [i, next] if side == 0 else [next, i]:
				st.set_uv(Vector2((j + 1) * 0.104, side))
				st.add_vertex(edge[j])
	var m := ShaderMaterial.new()
	m.shader = preload("res://core/fx/fragments.gdshader")
	m.set_shader_parameter(&"proportions", k.shard)
	m.set_shader_parameter(&"gloss", k.get("gloss", 0.0))
	st.set_material(m)
	return st.commit()
