class_name CisternThreads
# Meshes and materials for the hanging threads. Layout scatters the unused prop "kelp" over roofs and ledges;
# `dress` turns those into tufts of thread, so they are rooted in the rock without any searching at run time.

const CELL := 11.0

static var _materials := {}

static func material(energy := 1.2, settings := {}) -> ShaderMaterial:
	var key := str(energy, settings)
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://levels/l3_cisterns/threads.gdshader")
		m.set_shader_parameter("energy", energy)
		for k: String in settings:
			m.set_shader_parameter(k, settings[k])
		_materials[key] = m
	return _materials[key]

## strands: [root position, length, segments]. One surface.
static func mesh(strands: Array, seed_ := 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var points := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for s: Array in strands:
		var tone := Color(rng.randf(), rng.randf_range(0.45, 1.0), clampf(rng.randfn(0.4, 0.3), 0.0, 1.0))
		var first := points.size()
		var n: int = s[2]
		for i in n + 1:
			var t := float(i) / n
			for side: float in [-1.0, 1.0]:
				points.append(s[0] + Vector3.DOWN * s[1] * t)
				uv.append(Vector2(side, t))
				colors.append(tone)
			if i:
				var a := first + i * 2
				index.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out

static func tuft(count := 9, length := 2.6, spread := 0.55) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var strands := []
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread
		strands.append([Vector3(cos(a) * r, 0.25, sin(a) * r), length * rng.randf_range(0.3, 1.0) + 0.25, 7])
	return mesh(strands, 8)

## 0 blue to 1 green, by place.
static func region(p: Vector3) -> float:
	return smoothstep(-0.5, 0.9, sin(p.x * 0.11 + p.y * 0.07) + sin(p.z * 0.09 - p.y * 0.05 + 1.3))

static func dress(level: Node3D) -> void:
	var made := tuft()
	made.surface_set_material(0, material(0.9))
	var cells := {}
	for node: MultiMeshInstance3D in level.find_children("Scatter_kelp*", "MultiMeshInstance3D", true, false):
		node.multimesh.mesh = made
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.extra_cull_margin = 4.0
		for i in node.multimesh.instance_count:
			var t := node.multimesh.get_instance_transform(i)
			var at := node.position + t.origin
			var key := Vector3i((at / CELL).floor())
			var row: Array = cells.get(key, [Vector3.ZERO, 0.0])
			cells[key] = [row[0] + at * t.basis.y.length(), row[1] + t.basis.y.length()]
	# Every thick patch of threads lights the rock round it. Few and large: hundreds of small ones that overlap cost the card dear
	for key: Vector3i in cells:
		var weight: float = cells[key][1]
		if weight < 4.0:
			continue
		var at: Vector3 = cells[key][0] / weight - Vector3(0, 1.4, 0)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.10, 0.45, 1.0).lerp(Color(0.12, 1.0, 0.66), region(at) * 0.85)
		lamp.light_energy = clampf(0.8 + weight * 0.12, 1.0, 4.0)
		lamp.omni_range = CELL
		lamp.omni_attenuation = 1.0
		lamp.light_specular = 0.5
		lamp.light_volumetric_fog_energy = 0.8
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 42.0
		lamp.distance_fade_length = 12.0
		level.add_child(lamp)
		lamp.position = at
