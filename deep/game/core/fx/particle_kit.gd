class_name ParticleKit
# Definitions of the one-shot particle effects used by Fx.

const TEX := "res://core/fx/tex/%s.png"
# n count, life seconds, v speed range, spread degrees, g gravity, s size range (m), grow end scale,
# lead seconds already run when it is first drawn (a hit must show in its own frame, and hit-stop would hold it back),
# tex, tint start>end, add additive, stretch aligns quads to velocity, drag, box spawn half extents
const CONTACT := [&"needles", &"pale_needles", &"lint", &"flakes"]
const KINDS := {
	needles = {n = 9, life = 0.26, v = [2.2, 5.8], spread = 26, g = -13, s = [0.012, 0.027], energy = 1.0, grow = 0.33, tex = "dot", a = "631315", b = "30070660", stretch = 4.2, lead = 0.026},
	pale_needles = {n = 9, life = 0.26, v = [2.2, 5.8], spread = 26, g = -13, s = [0.012, 0.027], energy = 1.0, grow = 0.33, tex = "dot", a = "ccb692", b = "80776060", stretch = 4.2, lead = 0.026},
	lint = {n = 5, life = 0.32, v = [0.55, 1.65], spread = 66, g = -0.45, s = [0.095, 0.18], grow = 1.37, tex = "smoke_0", a = "e9cc9eea", energy = 1.0, soft = 0.055, b = "8a705300", drag = 2.1, lead = 0.04},
	flakes = {shard = true, n = 7, life = 0.32, v = [1.5, 3.7], spread = 62, g = -14.0, s = [0.016, 0.034], energy = 0.5075, grow = 0.47, tex = "dot", a = "e7cbaa", b = "926c48c0", stretch = 1.8, lead = 0.035},
	sparks = {n = 14, life = 0.45, v = [3.0, 9.0], spread = 55, g = -14, s = [0.02, 0.035], grow = 0.2, tex = "spark", a = "ffe2a0", b = "ff5a10", add = true, stretch = 7.0, energy = 5.0},
	sparks_big = {n = 60, life = 0.9, v = [4.0, 16.0], spread = 80, g = -14, s = [0.025, 0.05], grow = 0.2, tex = "spark", a = "fff0c0", b = "ff4a08", add = true, stretch = 7.0, energy = 7.0},
	dust = {n = 7, life = 0.9, v = [0.4, 1.8], spread = 45, g = -0.6, s = [0.18, 0.4], grow = 2.4, tex = "smoke_0", a = "8f8a8250", b = "8f8a8200", drag = 2.0},
	chips = {n = 9, life = 0.6, v = [2.0, 5.5], spread = 50, g = -16, s = [0.015, 0.045], grow = 0.8, tex = "dot", a = "a59f94", b = "6b665f"},
	soil = {n = 10, life = 0.7, v = [1.5, 4.5], spread = 42, g = -13, s = [0.015, 0.05], grow = 0.8, tex = "dot", a = "4a3826", b = "2f2418"},
	blades = {n = 12, life = 1.1, v = [1.2, 3.6], spread = 50, g = -6, s = [0.01, 0.018], grow = 0.8, tex = "spark", a = "7d9a48", b = "4c6630", stretch = 4.5, drag = 1.5},
	sand = {n = 16, life = 0.6, v = [1.5, 5.0], spread = 34, g = -14, s = [0.01, 0.026], grow = 0.7, tex = "dot", a = "d8c294", b = "b09a6c"},
	sand_puff = {n = 6, life = 0.8, v = [0.5, 1.8], spread = 38, g = -1.4, s = [0.14, 0.3], grow = 2.2, tex = "smoke_0", a = "cdb88870", b = "cdb88800", drag = 2.2},
	splinters = {n = 10, life = 0.6, v = [2.0, 5.0], spread = 50, g = -15, s = [0.012, 0.025], grow = 0.8, tex = "spark", a = "b08a58", b = "6b4c2a", stretch = 5.0},
	splash = {n = 18, life = 0.55, v = [2.0, 5.0], spread = 28, g = -13, s = [0.03, 0.08], grow = 0.4, tex = "dot", a = "cfe6f0a0", b = "9fc4d400", stretch = 2.5},
	blood = {n = 16, life = 0.6, v = [1.5, 6.0], spread = 32, g = -13, s = [0.03, 0.085], grow = 0.5, tex = "dot", a = "7c0709f0", b = "3a0203c0", stretch = 2.6},
	splat = {n = 20, life = 0.4, v = [1.0, 4.6], spread = 66, g = -10, s = [0.035, 0.12], grow = 0.35, tex = "dot", a = "4a0205f8", b = "240103d0", stretch = 2.2, lead = 0.05, energy = 1.0},
	splat_pale = {n = 20, life = 0.4, v = [1.0, 4.6], spread = 66, g = -10, s = [0.035, 0.12], grow = 0.35, tex = "dot", a = "b4a67af8", b = "6e6446c0", stretch = 2.2, lead = 0.05},
	puff = {n = 2, life = 0.22, v = [0.1, 0.5], spread = 60, g = 0.0, s = [0.26, 0.38], grow = 2.2, tex = "smoke_1", a = "8c1018d0", b = "60080c00", drag = 2.0, lead = 0.02},
	mist = {n = 5, life = 0.5, v = [0.4, 1.8], spread = 40, g = -1.0, s = [0.2, 0.42], grow = 2.0, tex = "smoke_1", a = "7a0b0c90", b = "4a060600", drag = 3.0},
	ichor = {n = 16, life = 0.6, v = [1.5, 6.0], spread = 32, g = -13, s = [0.03, 0.085], grow = 0.5, tex = "dot", a = "d8cfae", b = "8c8468c0", stretch = 2.6},
	gore = {n = 44, life = 0.9, v = [2.0, 8.0], spread = 120, g = -13, s = [0.04, 0.13], grow = 0.5, tex = "dot", a = "860a0c", b = "3a0203c0", stretch = 2.2},
	acid = {n = 30, life = 0.7, v = [1.5, 6.0], spread = 75, g = -13, s = [0.04, 0.12], grow = 0.4, tex = "dot", a = "c8f53c", b = "6f9a10a0", stretch = 2.0, energy = 1.6},
	acid_haze = {n = 8, life = 1.6, v = [0.3, 1.0], spread = 70, g = 0.4, s = [0.4, 0.9], grow = 2.2, tex = "smoke_1", a = "a8d83050", b = "a8d83000", drag = 1.5},
	steam = {n = 10, life = 1.4, v = [0.8, 2.4], spread = 26, g = 1.0, s = [0.3, 0.7], grow = 2.4, tex = "smoke_0", a = "e8eef060", b = "e8eef000", drag = 1.5},
	muzzle_smoke = {n = 4, life = 0.7, v = [0.5, 1.6], spread = 14, g = 0.7, s = [0.05, 0.1], grow = 4.0, tex = "smoke_0", a = "c8c4bc38", b = "c8c4bc00", drag = 3.0},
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
	if not _materials.has(kind):
		_materials[kind] = [_process(k), _mesh(k)]
	p.process_material = _materials[kind][0]
	p.draw_pass_1 = _materials[kind][1]
	return p

static func _process(k: Dictionary) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.FORWARD
	m.spread = k.spread
	m.initial_velocity_min = k.v[0]
	m.initial_velocity_max = k.v[1]
	m.gravity = Vector3(0, k.g, 0)
	m.scale_min = k.s[0]
	m.scale_max = k.s[1]
	var drag: float = k.get("drag", 0.0)
	m.damping_min = drag
	m.damping_max = drag * 1.6
	if not k.has("stretch"):
		m.angle_min = -180.0
		m.angle_max = 180.0
	var curve := Curve.new()
	curve.max_value = maxf(1.0, k.grow)
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, k.grow))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	m.scale_curve = curve_tex
	var ramp := Gradient.new()
	ramp.set_color(0, Color(k.a))
	ramp.set_color(1, Color(k.b))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	m.color_ramp = ramp_tex
	return m

static func _mesh(k: Dictionary) -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, k.get("stretch", 1.0))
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
	if k.get("shard"):
		# An angular flake with a broken point.
		m.albedo_texture = null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
			Vector3(-0.45, 0.8, 0), Vector3(0.5, 0.11, 0), Vector3(0.17, -0.94, 0), Vector3(-0.29, -0.38, 0)])
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var shard := ArrayMesh.new()
		shard.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		shard.surface_set_material(0, m)
		return shard
	q.material = m
	return q
