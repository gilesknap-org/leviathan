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
## Island's shore at the waterline: metres from the middle, every 7.5 degrees from +Z towards +X.
const SHORE: PackedFloat32Array = [89.0, 92.1, 95.4, 99.1, 103.0, 114.5, 121.3, 122.7, 139.5, 141.7, 144.7, 146.5, 144.4, 144.7, 142.4, 142.9, 135.1,
	125.3, 115.8, 107.9, 106.2, 100.8, 99.2, 98.2, 92.2, 90.4, 93.0, 98.8, 101.3, 103.1, 109.4, 117.6, 122.2, 131.2, 140.9, 148.4, 146.8, 147.3, 139.0,
	129.6, 119.4, 113.6, 106.1, 101.4, 94.2, 91.9, 90.4, 87.7]
const BOW := Vector3(0, 0.0, -6.6)
## The one great wave that nobody expected and that throws her on the jetty. The beat `wave` is the moment its foot reaches her;
## the crest is over her a second later. It stands up out of the dark in the second before, and the sea is drawn down ahead of
## it. All of it is in sea_waves.gdshaderinc too, the same sums.
const SURGE := 56.5
const SURGE_BY := Vector2(-9.3, 118.3)
const SURGE_WAY := Vector2(-0.9397, 0.3420)
## How much of its height and of its slope she takes: she is heavy and it is gone in two seconds. What it draws away from
## under her she follows down.
const SURGE_LIFT := 0.44
const SURGE_TILT := 0.36

var _sheet := MeshInstance3D.new()
var _water: ShaderMaterial
var _drops: ShaderMaterial
var _flood := MeshInstance3D.new()
var _torn := MeshInstance3D.new()
var _throws: ShaderMaterial
var _way := 4.0
var _was := Vector3.INF
var _was_at := 0.0
var _deep := 0.0
var _slam := 0.0
var _plunge := 0.0

## What the scene's clock is ahead of ours.
var late := 0.0
var _surge := SURGE

func build(_scene: Node3D, beats: Dictionary) -> void:
	late = beats.get(&"island", ISLAND) - ISLAND
	_surge = float(beats.get(&"wave", SURGE + late)) - late
	_water = StormAir.material(HERE + "sea.gdshader")
	_water.set_shader_parameter(&"chop", load(HERE + "sea_chop.webp"))
	_water.set_shader_parameter(&"ripple", load(HERE + "sea_ripple.webp"))
	_water.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	_water.set_shader_parameter(&"hull", load(HERE + "sea_hull.png"))
	_water.set_shader_parameter(&"shore", _table([SHORE], 200.0))
	share_swell(_water)
	StormAir.tell(&"origin", global_position)
	_sheet.mesh = _disc()
	_sheet.material_override = _water
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sheet.extra_cull_margin = 12.0
	add_child(_sheet)
	# What flies off the wave she pushes
	_drops = StormAir.material(HERE + "sea_drops.gdshader")
	_drops.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	_drops.set_shader_parameter(&"sheets", load(HERE + "spray.webp"))
	share_swell(_drops)
	var crowd := MeshInstance3D.new()
	crowd.mesh = LandingStorm._crowd(int(2600 * float(Quality.get_value("particles"))))
	crowd.material_override = _drops
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crowd.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(crowd)
	_flood.mesh = BoxMesh.new()
	(_flood.mesh as BoxMesh).size = Vector3(3.40, 3.32, 4.0)
	var stands := StormAir.material(HERE + "sea_flood.gdshader")
	stands.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	share_swell(stands)
	_flood.material_override = stands
	_flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flood.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_flood)
	_throws = StormAir.material(HERE + "sea_surge.gdshader")
	_throws.set_shader_parameter(&"sheets", load(HERE + "spray.webp"))
	share_swell(_throws)
	_torn.mesh = LandingStorm._crowd(int(5200 * float(Quality.get_value("particles"))))
	_torn.material_override = _throws
	_torn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_torn.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_torn)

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
	to.set_shader_parameter(&"surge_at", _surge)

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
	while r < 2200.0:
		radii.append(r)
		r += maxf(0.14 if r < 10.0 else 0.42, r * 0.021)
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

## Height of the great wave alone, `tau` seconds after its foot has reached her.
static func surge(x: float, z: float, tau: float) -> float:
	if tau <= -2.1 or tau >= 9.0:
		return 0.0
	var r := Vector2(x, z) - SURGE_BY
	var u := r.dot(Vector2(SURGE_WAY.y, -SURGE_WAY.x))
	var ahead := r.dot(SURGE_WAY) - 10.0 * (tau - 1.0) + 1.6 * sin(u * 0.11 + 0.7) + 0.7 * sin(u * 0.27 + 2.0) - 1.667 + 0.006 * u * u
	var here := smoothstep(88.0, 104.0, Vector2(x, z).length()) * smoothstep(75.0, 35.0, absf(u)) * smoothstep(9.0, 4.0, tau)
	var crest := 7.4 * (1.0 + 0.12 * sin(u * 0.21 + 0.4) + 0.07 * sin(u * 0.47)) * smoothstep(-1.7, -0.7, tau)
	var e := ahead / (4.4 if ahead > 0.0 else 9.0)
	var d := (ahead - 19.0) / 10.0
	return here * (crest * exp(-e * e) - 1.3 * exp(-d * d) * smoothstep(-2.1, -1.0, tau))

func height(x: float, z: float, t: float) -> float:
	return swell(x, z, t - late).x + surge(x, z, t - late - _surge)

func normal(x: float, z: float, t: float) -> Vector3:
	var s := swell(x, z, t - late)
	var tau := t - late - _surge
	var h := surge(x, z, tau)
	s += Vector3(0.0, surge(x + 0.05, z, tau) - h, surge(x, z + 0.05, tau) - h) * 20.0
	return Vector3(-s.y, 1.0, -s.z).normalized()

## The boat's seat on this water: heave, pitch and roll from the whole of her hull. `yaw` in radians, 0 is bow to -Z.
func ride(x: float, z: float, yaw: float, t: float) -> Transform3D:
	var turn := Basis(Vector3.UP, yaw)
	var lift := 0.0
	var pitch := 0.0
	var roll := 0.0
	var tau := t - late - _surge
	var great := Vector3.ZERO
	for along: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		for side: float in [-1.7, 1.7]:
			var p := turn * Vector3(side, 0, along) + Vector3(x, 0, z)
			var h := swell(p.x, p.z, t - late).x
			lift += h * 0.1
			pitch += h * along / 180.0
			roll += h * side / 28.9
			if tau > -2.1:
				h = surge(p.x, p.z, tau)
				great += Vector3(h * along / 180.0, h * 0.1, h * side / 28.9)
	if tau > -2.1:
		lift += great.y * (SURGE_LIFT if great.y > 0.0 else 1.0)
		pitch += great.x * SURGE_TILT
		# Down its back she hardly rolls the other way: by then she is being driven at the jetty
		roll += great.z * SURGE_TILT * (1.0 if great.z > 0.0 else 0.36)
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
	var tau := t - late - _surge
	_flood.visible = tau > 0.0 and tau < 2.0
	_torn.visible = tau > -1.0 and tau < 5.0
	_flood.transform = boat * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, -1.65))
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
			_both(&"track", flat.normalized())
	_both(&"boat_at", Vector2(there.x, there.z))
	_both(&"plunge", _plunge)
	_deep = deep
	_was = there
	_was_at = t
	_both(&"way", _way)

func _both(name_: StringName, value: Variant) -> void:
	_water.set_shader_parameter(name_, value)
	_drops.set_shader_parameter(name_, value)

## The boat's own lamps on the water about her: [place in the world, reach, colour], up to eight.
func own_lamps(lamps: Array) -> void:
	var where: Array[Vector4] = []
	var color := PackedVector3Array()
	for i in 8:
		var l: Array = lamps[i] if i < lamps.size() else [Vector3.ZERO, 0.0, Color.BLACK]
		where.append(Vector4(l[0].x, l[0].y, l[0].z, l[1]))
		color.append(Vector3(l[2].r, l[2].g, l[2].b))
	_both(&"own", where)
	_both(&"own_color", color)

## The lamps ashore that lie on the water: [place in the scene, reach, colour], up to eight.
func reflect(lamps: Array) -> void:
	var where: Array[Vector4] = []
	var color := PackedVector3Array()
	for i in 8:
		var l: Array = lamps[i] if i < lamps.size() else [Vector3.ZERO, 0.0, Color.BLACK]
		where.append(Vector4(l[0].x, l[0].y, l[0].z, l[1]))
		color.append(Vector3(l[2].r, l[2].g, l[2].b))
	for m: ShaderMaterial in [_water, _throws]:
		m.set_shader_parameter(&"lamps", where)
		m.set_shader_parameter(&"lamp_color", color)
