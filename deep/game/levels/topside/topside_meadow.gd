class_name TopsideMeadow extends Node3D
# Grass, heather and flowers over the whole island. A few MultiMeshes are shared by every tile; the shader reads the ground
# picture to decide what grows, how high it stands and when it hands over to the next, coarser tier.

const TILE := 10.0
const HERE := "res://levels/topside/"

## name, tile size, plants to a tile, builder, near, far, settings
const KINDS := [
	["Blades", 10.0, 5800, "tuft", 0.0, 21.0, {tall = 0.44}],
	["Tufts", 10.0, 1000, "sheaf", 21.0, 62.0, {tall = 0.62, fade = 7.0}],
	["Swathes", 20.0, 900, "swathe", 62.0, 190.0, {tall = 0.78, fade = 14.0}],
	["Tussocks", 10.0, 34, "tussock", 0.0, 95.0, {tall = 0.95, fade = 10.0, tip_a = "87944a", tip_b = "c2ae72"}],
	["Thrift", 10.0, 620, "thrift", 0.0, 64.0, {flower = 1.0, bloom = "e06a94", drift = 0.60, tall = 0.30, shift = Vector2(3.1, 7.7), fade = 9.0}],
	["Cotton", 10.0, 380, "cotton", 0.0, 60.0, {flower = 1.0, bloom = "fff6e6", drift = 0.66, tall = 0.52, shift = Vector2(11.3, 2.9), fade = 9.0}],
	["Buttercups", 10.0, 620, "daisy", 0.0, 46.0, {flower = 1.0, bloom = "f6c21c", drift = 0.60, tall = 0.36, shift = Vector2(5.9, 13.1), fade = 8.0}],
	["Heather", 10.0, 170, "heather", 0.0, 90.0, {flower = 1.0, bloom = "a8588f", drift = 0.56, tall = 0.42, shift = Vector2(0.0, 0.0), channel = 1.0, fade = 12.0}],
]

var materials: Array[ShaderMaterial] = []
## Things that part the grass: at most four, xyz and radius.
var waders: Array[Node3D] = []

func grow(high: Texture2D, paint: Texture2D) -> void:
	var tall := high.get_image()
	var mask := paint.get_image()
	var shader: Shader = load(HERE + "shaders/grass.gdshader")
	var share: float = Quality.get_value("scatter")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for kind: Array in KINDS:
		var look := ShaderMaterial.new()
		look.shader = shader
		look.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
		look.set_shader_parameter(&"ground_h", high)
		look.set_shader_parameter(&"ground_m", paint)
		look.set_shader_parameter(&"near", kind[4])
		look.set_shader_parameter(&"far", kind[5])
		for key: String in kind[6]:
			var v: Variant = kind[6][key]
			look.set_shader_parameter(key, Color(v) if v is String else v)
		materials.append(look)
		var tile: float = kind[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = call("_" + kind[3])
		mm.mesh.surface_set_material(0, look)
		mm.instance_count = int(kind[2] * share)
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf() * tile, 0, rng.randf() * tile)))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		var cells := int(tile * 2.0)
		for j in range(0, mask.get_height() - 1, cells):
			for i in range(0, mask.get_width() - 1, cells):
				var most := 0.0
				var low := INF
				var top := -INF
				for v in range(j, mini(j + cells + 1, mask.get_height()), 4):
					for u in range(i, mini(i + cells + 1, mask.get_width()), 4):
						most = maxf(most, mask.get_pixel(u, v).r)
						var y := tall.get_pixel(u, v).r
						low = minf(low, y)
						top = maxf(top, y)
				if most < 0.12:
					continue
				var node := MultiMeshInstance3D.new()
				node.multimesh = mm
				node.position = Vector3(-130.0 + i * 0.5, 0, -170.0 + j * 0.5)
				node.custom_aabb = AABB(Vector3(-1, low - 2.0, -1), Vector3(tile + 2.0, top - low + 5.0, tile + 2.0))
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				var slack: float = tile * 0.75 + kind[6].get("fade", 8.0)
				node.visibility_range_end = kind[5] + slack
				if kind[4] > 0.0:
					node.visibility_range_begin = maxf(kind[4] - slack - 4.0, 0.0)
				add_child(node)

func _process(_delta: float) -> void:
	var feet := PackedVector4Array()
	for w in waders:
		if is_instance_valid(w) and feet.size() < 4:
			feet.append(Vector4(w.global_position.x, w.global_position.y, w.global_position.z, 0.75))
	while feet.size() < 4:
		feet.append(Vector4.ZERO)
	for m in materials:
		m.set_shader_parameter(&"feet", feet)

# ---- Plants. UV.y is the height up the plant, vertex colour red marks the petals. All about a metre tall before scaling.

var _st: SurfaceTool

func _begin() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _point(p: Vector3, n: Vector3, bloom := 0.0) -> void:
	_st.set_color(Color(bloom, 0, 0))
	_st.set_normal(n)
	_st.set_uv(Vector2(0, clampf(p.y, 0.0, 1.0)))
	_st.add_vertex(p)

## One curved blade from the ground: `steps` of it, narrowing to a point.
func _blade(foot: Vector3, turn: float, tall: float, wide: float, lean: float, steps := 2, bloom := 0.0) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-out.z, 0, out.x) * wide * 0.5
	var last := [foot - side, foot + side]
	var n := (out + Vector3.UP * 0.4).normalized()
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var mid := foot + out * lean * t * t * tall + Vector3.UP * tall * (t - 0.18 * lean * t * t)
		if i == steps:
			for p: Vector3 in [last[0], mid, last[1]]:
				_point(p, n, bloom)
			break
		var w := side * (1.0 - t * 0.55)
		for p: Vector3 in [last[0], mid - w, last[1], last[1], mid - w, mid + w]:
			_point(p, n, bloom)
		last = [mid - w, mid + w]

func _tuft() -> Mesh:
	_begin()
	for i in 5:
		var a := i * 1.7 + 0.4
		_blade(Vector3(cos(a * 2.1), 0, sin(a * 2.1)) * 0.09, a, [1.0, 0.72, 0.9, 0.5, 0.62][i], 0.018, 0.34 + 0.1 * i, 2)
	return _st.commit()

func _sheaf() -> Mesh:
	_begin()
	for i in 5:
		var a := i * 2.4
		_blade(Vector3(cos(a), 0, sin(a)) * 0.16, a + 0.5, 0.72 + 0.07 * i, 0.045, 0.42, 1)
	return _st.commit()

func _swathe() -> Mesh:
	_begin()
	for i in 5:
		var a := i * 2.4
		_blade(Vector3(cos(a), 0, sin(a)) * 0.42, a + 0.9, 0.7 + 0.08 * i, 0.15, 0.5, 1)
	return _st.commit()

func _tussock() -> Mesh:
	_begin()
	for i in 46:
		var a := i * 2.39996
		var r := sqrt(i / 46.0) * 0.26
		_blade(Vector3(cos(a), 0, sin(a)) * r, a, 0.95 - r * 0.9 + 0.12 * sin(i * 1.7), 0.022, 0.5 + r * 3.2, 2)
	return _st.commit()

## A round head: two rings and a cap, petals on the outside.
func _ball(at: Vector3, r: float, squash := 0.8, sides := 6) -> void:
	var rings := [[0.0, -0.75], [0.95, -0.15], [0.72, 0.6], [0.0, 0.95]]
	for k in 3:
		for i in sides:
			var corner := func(ring: Array, turn: int) -> Vector3:
				var a := TAU * turn / sides
				return at + Vector3(cos(a) * r * float(ring[0]), r * squash * float(ring[1]), sin(a) * r * float(ring[0]))
			var p: Vector3 = corner.call(rings[k], i)
			var q: Vector3 = corner.call(rings[k], i + 1)
			var u: Vector3 = corner.call(rings[k + 1], i)
			var v: Vector3 = corner.call(rings[k + 1], i + 1)
			for w: Vector3 in ([p, u, v] if k == 0 else [p, u, q] if k == 2 else [p, u, q, q, u, v]):
				_point(w, (w - at).normalized() * 2.0, 1.0)

func _thrift() -> Mesh:
	_begin()
	for i in 9:
		var a := i * 2.4
		_blade(Vector3(cos(a), 0, sin(a)) * 0.08, a, 0.42, 0.03, 0.9, 1)
	for i in 3:
		var a := i * 2.1 + 0.3
		var top := Vector3(cos(a) * 0.13, 0.80 + 0.09 * i, sin(a) * 0.13)
		_blade(Vector3.ZERO, a, top.y, 0.018, 0.16, 1)
		_ball(top, 0.062)
	return _st.commit()

func _cotton() -> Mesh:
	_begin()
	for i in 4:
		var a := i * 1.9
		var top := Vector3(cos(a) * 0.20, 0.72 + 0.09 * i, sin(a) * 0.20)
		_blade(Vector3(cos(a), 0, sin(a)) * 0.05, a, top.y + 0.06, 0.012, 0.22, 1)
		_ball(top, 0.034, 1.7, 4)
	return _st.commit()

func _daisy() -> Mesh:
	_begin()
	for i in 4:
		var a := i * 1.7
		var top := Vector3(cos(a) * 0.17, 0.66 + 0.1 * i, sin(a) * 0.17)
		_blade(Vector3(cos(a), 0, sin(a)) * 0.04, a, top.y, 0.014, 0.2, 1)
		for k in 5:
			var b := TAU * k / 5.0
			var c := b + 0.8
			for v: Vector3 in [top, top + Vector3(cos(b), 0.5, sin(b)) * 0.05, top + Vector3(cos(c), 0.5, sin(c)) * 0.05]:
				_point(v, Vector3.UP, 1.0)
	return _st.commit()

func _heather() -> Mesh:
	_begin()
	for i in 26:
		var a := i * 2.39996
		var r := sqrt(i / 26.0) * 0.34
		var foot := Vector3(cos(a), 0, sin(a)) * r
		var tall := 0.9 - r * 1.1
		_blade(foot, a, tall * 0.62, 0.05, 0.5, 1)
		_blade(foot + Vector3(cos(a) * 0.12, tall * 0.34, sin(a) * 0.12), a, tall * 0.62, 0.065, 0.45, 1, 1.0)
	return _st.commit()
