class_name TopsideMeadow extends Node3D
# Grass, heather and flowers over the whole island. A few MultiMeshes are shared by every tile; the shader reads the ground
# picture to decide what grows, how high it stands and when it hands over to the next, coarser tier. A plant that the shader
# leaves out costs as much as one that shows, so each kind is dealt into slices by the number that decides which plants go
# first, and a tile gets only the slices of which something can show there.

const SLICES := 2
const HERE := "res://levels/topside/"

## name, tile size, plants to a tile, builder, near, far, settings
const KINDS := [
	["Blades", 5.0, 1450, "tuft", 0.0, 21.0, {tall = 0.44}],
	["Tufts", 10.0, 1000, "sheaf", 21.0, 62.0, {tall = 0.62, fade = 7.0}],
	["Swathes", 20.0, 900, "swathe", 62.0, 190.0, {tall = 0.78, fade = 14.0}],
	["Tussocks", 10.0, 34, "tussock", 0.0, 95.0, {tall = 0.95, fade = 10.0, tip_a = "87944a", tip_b = "c2ae72"}],
	["Thrift", 10.0, 620, "thrift", 0.0, 17.0, {flower = 1.0, bloom = "e06a94", drift = 0.60, tall = 0.30, shift = Vector2(3.1, 7.7), fade = 5.0}],
	["ThriftFar", 10.0, 620, "thrift_far", 17.0, 64.0, {flower = 1.0, bloom = "e06a94", drift = 0.60, tall = 0.30, shift = Vector2(3.1, 7.7), fade = 5.0}],
	["Cotton", 10.0, 380, "cotton", 0.0, 17.0, {flower = 1.0, bloom = "fff6e6", drift = 0.66, tall = 0.52, shift = Vector2(11.3, 2.9), fade = 5.0}],
	["CottonFar", 10.0, 380, "cotton_far", 17.0, 60.0, {flower = 1.0, bloom = "fff6e6", drift = 0.66, tall = 0.52, shift = Vector2(11.3, 2.9), fade = 5.0}],
	["Buttercups", 10.0, 620, "daisy", 0.0, 46.0, {flower = 1.0, bloom = "f6c21c", drift = 0.60, tall = 0.36, shift = Vector2(5.9, 13.1), fade = 8.0}],
	["Heather", 10.0, 170, "heather", 0.0, 90.0, {flower = 1.0, bloom = "a8588f", drift = 0.56, tall = 0.42, shift = Vector2(0.0, 0.0), channel = 1.0, fade = 12.0}],
]

var materials: Array[ShaderMaterial] = []
## Things that part the grass: at most four, xyz and radius.
var waders: Array[Node3D] = []

func grow(high: Texture2D, paint: Texture2D) -> void:
	_survey(high.get_image(), paint.get_image())
	var shader: Shader = load(HERE + "shaders/grass.gdshader")
	var share: float = Quality.get_value("scatter")
	var rng := RandomNumberGenerator.new()
	for kind: Array in KINDS:
		# While the level is still coming in, a kind to a picture, or the loading screen stands still
		if Game.placing:
			await get_tree().process_frame
		# A flower far off stands where the same flower stands close by
		rng.seed = hash(String(kind[0]).trim_suffix("Far"))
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
		var mesh: Mesh = call("_" + kind[3])
		mesh.surface_set_material(0, look)
		var deal: Array[MultiMesh] = []
		for slice in SLICES:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = ceili(kind[2] * share / SLICES)
			for i in mm.instance_count:
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf() * tile, 0, rng.randf() * tile)))
				mm.set_instance_custom_data(i, Color((slice + rng.randf()) / SLICES, rng.randf(), rng.randf(), rng.randf()))
			deal.append(mm)
		var fade: float = kind[6].get("fade", 8.0)
		var wanted := _wanted(kind[6])
		var step := int(tile)
		for j in range(0, _deep - 1, step):
			for i in range(0, _wide - 1, step):
				var most := 0.0
				var low := INF
				var top := -INF
				for v in range(j, mini(j + step + 1, _deep)):
					for at in range(v * _wide + i, v * _wide + mini(i + step + 1, _wide)):
						most = maxf(most, wanted[at])
						low = minf(low, _tall[at])
						top = maxf(top, _tall[at])
				if most < 0.04:
					continue
				var box := AABB(Vector3(-1, low - 2.0, -1), Vector3(tile + 2.0, top - low + 5.0, tile + 2.0))
				var slack := Vector3(tile, top - low + 1.0, tile).length() * 0.5
				for slice in SLICES:
					if slice * 0.92 / SLICES + 0.04 > most:
						break
					var node := MultiMeshInstance3D.new()
					node.multimesh = deal[slice]
					node.position = Vector3(-130.0 + i, 0, -170.0 + j)
					node.custom_aabb = box
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
					# As in the shader: the first plants of a tier leave first
					node.visibility_range_end = kind[5] + fade * (2.0 * (slice + 1) / SLICES - 1.0) + slack
					if kind[4] > 0.0:
						node.visibility_range_begin = maxf(kind[4] + fade * (2.0 * slice / SLICES - 1.0) - 3.0 - slack, 0.0)
					add_child(node)
	_red.clear()
	_tall.clear()

## The ground pictures, a value to the metre: how thick the grass is, how high the ground.
var _red: PackedFloat32Array
var _tall: PackedFloat32Array
var _wide: int
var _deep: int

func _survey(tall: Image, mask: Image) -> void:
	_wide = (mask.get_width() + 1) / 2
	_deep = (mask.get_height() + 1) / 2
	for j in _deep:
		for i in _wide:
			var red := mask.get_pixel(i * 2, j * 2).r
			_red.append(red if red > 0.03 else 0.0)
			_tall.append(tall.get_pixel(i * 2, j * 2).r)

## The most that any plant of this kind can want at each metre: `want` in the shader, a little on the safe side.
func _wanted(look: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_red.size())
	if not look.has("flower"):
		for at in _red.size():
			out[at] = _red[at] + 0.08 if _red[at] > 0.0 else 0.0
		return out
	var noise := (load("res://world/textures/noise/noise.webp") as Texture2D).get_image()
	if noise.is_compressed():
		noise.decompress()
	noise.clear_mipmaps()
	noise.convert(Image.FORMAT_RGBA8)
	var dots := noise.get_data()
	var size := noise.get_width()
	var channel := 2 if look.get("channel", 0.0) > 0.5 else 1
	# The fine noise goes round once in nine metres: its highest value in every half metre
	const PARTS := 16
	var peaks := PackedFloat32Array()
	peaks.resize(PARTS * PARTS)
	var part := size / PARTS
	for v in size:
		for u in size:
			var cell := (v / part) * PARTS + u / part
			peaks[cell] = maxf(peaks[cell], dots[(v * size + u) * 4 + 3] / 255.0)
	var shift: Vector2 = look.shift
	for j in _deep:
		for i in _wide:
			var at := j * _wide + i
			if _red[at] <= 0.0:
				continue
			var x := i - 130.0
			var z := j - 170.0
			var u := posmod(int(floor((x * 0.021 + shift.x) * size)), size)
			var v := posmod(int(floor((z * 0.021 + shift.y) * size)), size)
			var bed := dots[(v * size + u) * 4 + channel] / 255.0 + 0.03
			var pu := int(floor(x * 0.11 * PARTS))
			var pv := int(floor(z * 0.11 * PARTS))
			var clump := 0.0
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				clump = maxf(clump, peaks[posmod(pv + q.y, PARTS) * PARTS + posmod(pu + q.x, PARTS)])
			out[at] = (_red[at] + 0.08) * smoothstep(look.drift, look.drift + 0.10, bed * 0.7 + clump * 0.3)
	return out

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

## Two pyramids on each other: what is left of a flower head from seventeen metres.
func _bead(at: Vector3, r: float, squash := 0.8) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		var b := TAU * (i + 1) / 3.0
		for end: float in [0.95, -0.75]:
			for p: Vector3 in [Vector3(cos(a), 0.1, sin(a)), Vector3(cos(b), 0.1, sin(b)), Vector3(0, end * squash, 0)]:
				_point(at + p * r, p * 2.0, 1.0)

func _thrift_far() -> Mesh:
	_begin()
	for i in 3:
		var a := i * 2.1 + 0.3
		_blade(Vector3(cos(a), 0, sin(a)) * 0.08, a, 0.42, 0.08, 0.9, 1)
		_bead(Vector3(cos(a) * 0.13, 0.80 + 0.09 * i, sin(a) * 0.13), 0.068)
	return _st.commit()

func _cotton_far() -> Mesh:
	_begin()
	for i in 4:
		var a := i * 1.9
		_bead(Vector3(cos(a) * 0.20, 0.72 + 0.09 * i, sin(a) * 0.20), 0.038, 1.7)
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
