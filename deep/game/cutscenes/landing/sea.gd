class_name LandingSea extends Node3D
# The sea the Nellie comes in over. height() gives the same swell the shader draws, so she can be seated on it; the shader
# adds only the short chop, a hand's breadth or two. Waves run towards +Z, out of the island's lee.

const HERE := "res://cutscenes/landing/"
const G := 9.81
## The sea, the weather and the island keep a clock of their own, on which the lightning shows the island at this time. Whoever
## calls them does so on the scene's clock: the beat `island` says how far apart the two are.
const ISLAND := 37.4
## metres trough to crest, metres long, degrees off +Z, radians. The phases are chosen for the scene: on her course the Nellie
## goes over a great one at 1.6 s; from 36 to 41, while the island is seen, and again from 45 to 51 she lies nearly
## level, and no crest comes before the jetty. The lee is long, so that the great swell belongs to the open sea.
const SWELL: Array[Vector4] = [
	Vector4(6.3, 118.0, 6.0, 5.28), Vector4(2.8, 92.0, -15.0, 3.85), Vector4(1.3, 58.0, 24.0, 3.12), Vector4(0.70, 36.0, -31.0, 5.52),
	Vector4(0.42, 22.0, 38.0, 0.94), Vector4(0.30, 15.0, -9.0, 4.08), Vector4(0.16, 10.0, 58.0, 1.90),
	# A shorter, steeper sea from ahead, only while she is seen from outside: she climbs, and her bow comes down at -4.2 and at 24.3
	Vector4(2.37, 54.4, -4.54, 2.47), Vector4(1.08, 29.4, 10.94, 3.65)]
const LONG := 7
# These four are also in sea_waves.gdshaderinc
const PEAK := 1.5
const MEAN := 0.3674
const LEE := Vector2(180.0, 430.0)
const CALM := 0.24
## Half the hull's width by height (rows, -1.6 to 3.0) and length (bow -7.3 to stern 7.45), a third of a metre to the unit.
const HULL: Array[PackedFloat32Array] = [
	[0.0, 0.15, 0.56, 0.98, 1.36, 1.55, 1.59, 1.6, 1.59, 1.57, 1.48, 1.3, 1.01, 0.57, 0.17],
	[0.0, 0.5, 1.01, 1.51, 1.86, 2.03, 2.05, 2.05, 2.05, 2.04, 2.02, 1.98, 1.92, 1.84, 1.69],
	[0.0, 0.74, 1.28, 1.77, 2.09, 2.23, 2.25, 2.25, 2.25, 2.23, 2.22, 2.19, 2.14, 2.08, 1.99],
	[0.2, 0.96, 1.51, 1.96, 2.23, 2.33, 2.35, 2.34, 2.34, 2.34, 2.33, 2.29, 2.26, 2.2, 2.14],
	[0.41, 1.18, 1.71, 2.11, 2.36, 2.43, 2.44, 2.44, 2.44, 2.43, 2.42, 2.4, 2.37, 2.31, 2.2],
	[0.6, 1.41, 1.86, 2.18, 2.34, 2.41, 2.42, 2.42, 2.42, 2.41, 2.39, 2.38, 2.37, 2.32, 2.26],
	[0.86, 1.53, 2.04, 2.3, 2.43, 2.48, 2.49, 2.49, 2.49, 2.49, 2.47, 2.45, 2.42, 2.37, 2.31],
	[0.96, 1.71, 2.07, 2.28, 2.41, 2.46, 2.46, 2.46, 2.46, 2.46, 2.45, 2.43, 2.39, 2.34, 2.24],
	[1.16, 1.78, 2.14, 2.32, 2.42, 2.44, 2.44, 2.44, 2.44, 2.44, 2.44, 2.39, 2.39, 2.34, 2.28],
	[1.26, 1.84, 2.14, 2.32, 2.42, 2.44, 2.44, 2.44, 2.44, 2.44, 2.44, 2.39, 2.39, 2.34, 2.28],
	[1.33, 1.84, 2.14, 2.32, 2.42, 2.44, 2.44, 2.44, 2.44, 2.44, 2.44, 2.39, 2.39, 2.34, 2.28]]
## Island's shore at the waterline: metres from the middle, every 7.5 degrees from +Z towards +X.
const SHORE: PackedFloat32Array = [89.0, 92.1, 95.4, 99.1, 103.0, 114.5, 121.3, 122.7, 139.5, 141.7, 144.7, 146.5, 144.4, 144.7, 142.4, 142.9, 135.1,
	125.3, 115.8, 107.9, 106.2, 100.8, 99.2, 98.2, 92.2, 90.4, 93.0, 98.8, 101.3, 103.1, 109.4, 117.6, 122.2, 131.2, 140.9, 148.4, 146.8, 147.3, 139.0,
	129.6, 119.4, 113.6, 106.1, 101.4, 94.2, 91.9, 90.4, 87.7]
const BOW := Vector3(0, 0.0, -6.6)

var _sheet := MeshInstance3D.new()
var _water: ShaderMaterial
var _way := 4.0
var _was := Vector3.INF
var _was_at := 0.0
var _deep := 0.0
var _slam := 0.0
var _plunge := 0.0

## What the scene's clock is ahead of ours.
var late := 0.0

func build(_scene: Node3D, beats: Dictionary) -> void:
	late = beats.get(&"island", ISLAND) - ISLAND
	_water = StormAir.material(HERE + "sea.gdshader")
	_water.set_shader_parameter(&"chop", load(HERE + "sea_chop.webp"))
	_water.set_shader_parameter(&"ripple", load(HERE + "sea_ripple.webp"))
	_water.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	_water.set_shader_parameter(&"hull", _table(HULL, 3.0))
	_water.set_shader_parameter(&"shore", _table([SHORE], 200.0))
	share_swell(_water)
	StormAir.tell(&"origin", global_position)
	_sheet.mesh = _disc()
	_sheet.material_override = _water
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sheet.extra_cull_margin = 12.0
	add_child(_sheet)

## For any material that has sea_waves.gdshaderinc in it.
func share_swell(to: ShaderMaterial) -> void:
	var waves: Array[Vector4] = []
	var phases := PackedFloat32Array()
	for w in SWELL:
		waves.append(Vector4(w.x, TAU / w.y, sin(deg_to_rad(w.z)), cos(deg_to_rad(w.z))))
		phases.append(w.w)
	to.set_shader_parameter(&"swell", waves)
	to.set_shader_parameter(&"phase", phases)
	to.set_shader_parameter(&"lee", LEE)
	to.set_shader_parameter(&"calm", CALM)

func _exit_tree() -> void:
	StormAir.forget()

static func _table(rows: Array, unit: float) -> ImageTexture:
	var img := Image.create_empty((rows[0] as PackedFloat32Array).size(), rows.size(), false, Image.FORMAT_RF)
	for y in rows.size():
		for x in img.get_width():
			img.set_pixel(x, y, Color(rows[y][x] / unit, 0, 0))
	return ImageTexture.create_from_image(img)

## Rings round the boat, fine beside her and wide at the horizon, so that every wave has about the same number of points on screen.
static func _disc() -> ArrayMesh:
	const SPOKES := 360
	var radii := PackedFloat32Array([0.0])
	var r := 0.5
	while r < 3800.0:
		radii.append(r)
		r += maxf(0.20 if r < 10.0 else 0.42, r * 0.021)
	var points := PackedVector3Array()
	points.resize(radii.size() * SPOKES)
	var index := PackedInt32Array()
	for i in radii.size():
		for s in SPOKES:
			points[i * SPOKES + s] = Vector3(sin(TAU * s / SPOKES), 0, cos(TAU * s / SPOKES)) * radii[i]
			if i:
				var a := (i - 1) * SPOKES + s
				var b := (i - 1) * SPOKES + (s + 1) % SPOKES
				index.append_array([a, a + SPOKES, b, b, a + SPOKES, b + SPOKES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# ---- the waves ---------------------------------------------------------

## How much of the short sea there is, 0 to 1.
static func fight(t: float) -> float:
	return maxf(1.0 - smoothstep(0.3, 4.0, t), smoothstep(18.5, 22.5, t) * (1.0 - smoothstep(27.4, 31.5, t)))

## Height and the slopes along x and z of the water at a place in the scene.
static func swell(x: float, z: float, t: float) -> Vector3:
	var sum := Vector3.ZERO
	var short := fight(t)
	for n in SWELL.size() if short > 0.0 else LONG:
		var w := SWELL[n]
		var k := TAU / w.y
		var way := Vector2(sin(deg_to_rad(w.z)), cos(deg_to_rad(w.z)))
		var a := (way.x * x + way.y * z) * k - sqrt(G * k) * t + w.w
		var e := exp(PEAK * (sin(a) - 1.0))
		var steep := w.x * k * PEAK * cos(a) * e
		sum += Vector3(w.x * (e - MEAN), way.x * steep, way.y * steep) * (1.0 if n < LONG else short)
	return sum * lerpf(CALM, 1.0, smoothstep(LEE.x, LEE.y, Vector2(x, z).length()))

func height(x: float, z: float, t: float) -> float:
	return swell(x, z, t - late).x

func normal(x: float, z: float, t: float) -> Vector3:
	var s := swell(x, z, t - late)
	return Vector3(-s.y, 1.0, -s.z).normalized()

## The boat's seat on this water: heave, pitch and roll from the whole of her hull. `yaw` in radians, 0 is bow to -Z.
func ride(x: float, z: float, yaw: float, t: float) -> Transform3D:
	var turn := Basis(Vector3.UP, yaw)
	var lift := 0.0
	var pitch := 0.0
	var roll := 0.0
	for along: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		for side: float in [-1.7, 1.7]:
			var p := turn * Vector3(side, 0, along) + Vector3(x, 0, z)
			var h := swell(p.x, p.z, t - late).x
			lift += h * 0.1
			pitch += h * along / 180.0
			roll += h * side / 28.9
	# She is heavy: she answers less than the water asks, and rolls less than she climbs
	var tilt := Basis.from_euler(Vector3(-atan(pitch) * 0.88, 0, atan(roll) * 0.7))
	return Transform3D(turn * tilt, Vector3(x, lift * 0.94, z))

## How hard the bow has just met the water, 0 to 1, as of the last at().
func slam(_t: float) -> float:
	return _slam

# ---- every frame -------------------------------------------------------

func at(t: float, boat: Transform3D) -> void:
	StormAir.tell(&"clock", t - late)
	var there := boat.origin
	_sheet.position = Vector3(there.x, 0, there.z)
	StormAir.tell(&"to_boat", (global_transform * boat).affine_inverse())
	var passed := t - _was_at
	var bow := boat * BOW
	var deep := height(bow.x, bow.z, t) - bow.y
	if _was.is_finite() and passed > 0.001 and _was.distance_to(there) < 3.0:
		var flat := Vector2(there.x - _was.x, there.z - _was.z)
		_way = lerpf(_way, minf(flat.length() / passed, 8.0), 1.0 - exp(-2.0 * passed))
		_slam = maxf(clampf((deep - _deep) / passed * 0.25 + deep * 1.1 - 0.35, 0.0, 1.0), _slam * exp(-2.4 * passed))
		_plunge = lerpf(_plunge, clampf(0.35 + deep * 0.55 + (deep - _deep) / passed * 0.16, 0.0, 1.0), 1.0 - exp(-6.0 * passed))
		if flat.length() > 0.004:
			_water.set_shader_parameter(&"track", flat.normalized())
	_water.set_shader_parameter(&"boat_at", Vector2(there.x, there.z))
	_water.set_shader_parameter(&"plunge", _plunge)
	_deep = deep
	_was = there
	_was_at = t
	_water.set_shader_parameter(&"way", _way)

## The boat's own lamps on the water about her: [place in the world, reach, colour], up to eight.
func own_lamps(lamps: Array) -> void:
	var where: Array[Vector4] = []
	var color := PackedVector3Array()
	for i in 8:
		var l: Array = lamps[i] if i < lamps.size() else [Vector3.ZERO, 0.0, Color.BLACK]
		where.append(Vector4(l[0].x, l[0].y, l[0].z, l[1]))
		color.append(Vector3(l[2].r, l[2].g, l[2].b))
	_water.set_shader_parameter(&"own", where)
	_water.set_shader_parameter(&"own_color", color)

## The lamps ashore that lie on the water: [place in the scene, reach, colour], up to eight.
func reflect(lamps: Array) -> void:
	var where: Array[Vector4] = []
	var color := PackedVector3Array()
	for i in 8:
		var l: Array = lamps[i] if i < lamps.size() else [Vector3.ZERO, 0.0, Color.BLACK]
		where.append(Vector4(l[0].x, l[0].y, l[0].z, l[1]))
		color.append(Vector3(l[2].r, l[2].g, l[2].b))
	_water.set_shader_parameter(&"lamps", where)
	_water.set_shader_parameter(&"lamp_color", color)
