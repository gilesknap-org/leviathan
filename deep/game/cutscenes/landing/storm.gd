class_name LandingStorm extends Node3D
# The weather over the landing: cloud, lightning and its thunder, rain, the sea that comes over the bow, the wheelhouse
# glass with its wipers, and the Nellie's own lamps, which are what all of it is seen by.

const HERE := "res://cutscenes/landing/"
const NOISE := "res://world/textures/noise/noise.webp"
## Half the wipers' arc and radians a second; the glass shader has the same two.
const REACH := 0.541
const PACE := 4.65
## The blades lean this far from upright in the model.
const REST := 0.595
const BLADE := 1.32
## The sea that comes over her at the end of the first shot from outside is still on the glass when we look out through it, and for so
## long it hides everything.
const FIRST_SEA := -0.62
const BLINDS := 0.42
## Seconds after the great wave has reached her that it is thrown over the roof.
const OVER := 0.6

var environment: Environment

var _glass: ShaderMaterial
var _spray: ShaderMaterial
var _wash: ShaderMaterial
var _hull: ShaderMaterial
var _rain: Array[ShaderMaterial] = []
var _drops: Array[MeshInstance3D] = []
var _sky := MeshInstance3D.new()
var _boat: Node3D
var _on_boat := Node3D.new()
var _wipers: Array[Array] = []
var _bolt := DirectionalLight3D.new()
var _search := SpotLight3D.new()
## When, how bright, bearing in degrees from dead ahead (starboard is positive), how high, how long it takes to fade, seconds to its thunder, thunder dB.
var _strokes: Array[Array] = []
## When, how hard, to which side.
var _seas: Array[Array] = []
var _throws: Array[Vector4] = [Vector4(-99, 0, 0, 0), Vector4(-99, 0, 0, 1), Vector4(-99, 0, 0, 2), Vector4(-99, 0, 0, 3)]
var _turn := 0
var _lip: ShaderMaterial
var _drift: MeshInstance3D
## When a lip of green water comes in over the port rail, and how hard.
const LIPS: Array[Vector2] = [Vector2(0.55, 1.0), Vector2(13.55, 0.85), Vector2(30.9, 0.6)]
var _slop := 0.0
## Her lamps, for the water about her: [place in the boat, reach, colour].
var _own: Array[Array] = []
var _moons: Array[DirectionalLight3D] = []
var _time := -1000.0
## What the scene's clock is ahead of the sea's (see LandingSea), and frames since we were made: the first ones draw everything once.
var _late := 0.0
var _frames := 0
var _was := Vector3.INF
var _sea: LandingSea
var _island := LandingSea.ISLAND
var _approach := 49.5
var _wave := 56.5
## Whether the scene begins with the long take, which looks at the island from high up before anybody in the cabin can see it.
var _take := false
## When the lightning opens the island at the top of the long take, on the parts' clock before the first picture in the wheelhouse.
const OPENS := -9.8
var _eye := Vector3.INF
var _flown := Vector3(0, 0, -4)

func build(scene: Node3D, boat: Node3D, beats: Dictionary) -> void:
	_boat = boat
	for s in scene.find_children("*", "LandingSea", true, false):
		_sea = s
	_late = beats.get(&"island", LandingSea.ISLAND) - LandingSea.ISLAND
	_approach = beats.get(&"approach", 49.5 + _late) - _late
	var island := _island
	_wave = beats.get(&"wave", 56.5 + _late) - _late
	# One of them shows the island, and there is no other near it
	_strokes = [[0.9, 0.34, -34.0, 0.16, 0.7, 2.6, -8.0], [8.9, 0.20, 62.0, 0.12, 0.6, 4.2, -14.0], [15.4, 0.30, -58.0, 0.15, 0.7, 3.4, -11.0],
		[island, 1.0, 11.0, 0.13, 0.9, 1.45, 2.0], [47.2, 0.22, -70.0, 0.15, 0.7, 3.0, -10.0],
		# Behind the wave, as it stands up
		[_wave - 1.1, 0.68, 66.0, 0.22, 1.0, 0.75, 0.0], [_wave + 2.1, 0.45, -30.0, 0.25, 0.7, 0.6, 0.0]]
	_take = has_take(beats)
	_seas = [[-4.3, 0.95, 0.0], [FIRST_SEA, 1.0, 0.7], [1.15, 0.9, -0.3], [13.6, 0.55, 0.5], [24.1, 0.9, 0.4], [26.3, 0.5, 0.2], [31.0, 0.5, 0.4], [_wave + OVER, 1.0, 0.7]]
	if _take:
		_seas.append_array([[-21.6, 0.95, 0.3], [-14.5, 0.7, -0.2]])
		_strokes.append([OPENS, 0.8, 11.0, 0.13, 0.9, INF, 0.0])      # too far off to be heard
	_make_air()
	_make_sky()
	_make_rain()
	boat.add_child(_on_boat)
	_make_water()
	_make_lip()
	_make_drift()
	_make_glass()
	_make_lamps()
	outside(false)
	_soak()
	_no_moon()
	if scene is Staging:
		(scene as Staging).loop(&"amb_storm", boat, -9.0)

# ---- parts -------------------------------------------------------------

## For the camera. Sky, haze and the light on the sea are made here, so the ambient light in it is only for the wheelhouse.
func _make_air() -> void:
	environment = WorldLook.make("storm")
	var world := get_world_3d().environment
	if world:
		environment = world.duplicate()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.sky = null
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.5
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.sdfgi_enabled = false
	environment.ssr_enabled = false
	environment.ssil_enabled = false
	environment.fog_enabled = false
	environment.volumetric_fog_density = 0.0

func _make_sky() -> void:
	var dome := SphereMesh.new()
	dome.radius = 2150.0          # the level itself begins at some 2390 metres when she is furthest from the island
	dome.height = 4300.0
	dome.radial_segments = 32
	dome.rings = 16
	var m := StormAir.material(HERE + "storm_sky.gdshader")
	m.set_shader_parameter(&"noise", load(NOISE))
	m.render_priority = -100
	_sky.mesh = dome
	_sky.material_override = m
	_quiet(_sky)
	add_child(_sky)

func _quiet(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

## `count` loose quads whose points carry their number and their corner: the shaders do the rest.
static func _crowd(count: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	points.resize(count * 4)
	index.resize(count * 6)
	for i in count:
		for c in 4:
			points[i * 4 + c] = Vector3(i, -1.0 if c == 0 or c == 3 else 1.0, 0.0 if c < 2 else 1.0)
		for c in 6:
			index[i * 6 + c] = i * 4 + [0, 1, 2, 0, 2, 3][c]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	return mesh

func _make_rain() -> void:
	var share: float = Quality.get_value("particles")
	for layer: Array in [[7000, Vector3(20, 14, 20), 0.0034, 0.028, 1.0], [6500, Vector3(80, 34, 80), 0.010, 0.050, 0.55], [6000, Vector3(190, 70, 190), 0.020, 0.060, 0.42]]:
		var m := StormAir.material(HERE + "storm_rain.gdshader")
		m.set_shader_parameter(&"box", layer[1])
		m.set_shader_parameter(&"thin", layer[2])
		m.set_shader_parameter(&"shutter", layer[3])
		m.set_shader_parameter(&"bright", layer[4])
		var sheet := MeshInstance3D.new()
		sheet.mesh = _crowd(int(layer[0] * share))
		sheet.material_override = m
		_quiet(sheet)
		add_child(sheet)
		_rain.append(m)
		_drops.append(sheet)

func _make_water() -> void:
	_spray = StormAir.material(HERE + "storm_spray.gdshader")
	_spray.set_shader_parameter(&"sheets", load(HERE + "spray.webp"))
	var crowd := MeshInstance3D.new()
	var mesh := _crowd(6400)
	# Its corners run 0 to 1 both ways
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y = points[i].y * 0.5 + 0.5
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	crowd.mesh = mesh
	crowd.material_override = _spray
	_quiet(crowd)
	add_child(crowd)
	# The foredeck, a little inside the bulwarks
	_wash = StormAir.material(HERE + "storm_wash.gdshader")
	_wash.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 29:
		var z := lerpf(-6.75, -3.98, i / 28.0)
		var half := lerpf(0.42, 2.12, pow(i / 28.0, 0.62))
		for j in 17:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(lerpf(-half, half, j / 16.0), lerpf(1.72, 1.29, i / 28.0), z))
	for i in 28:
		for j in 16:
			var a := i * 17 + j
			for k: int in [a, a + 1, a + 17, a + 1, a + 18, a + 17]:
				tool.add_index(k)
	var wash := MeshInstance3D.new()
	wash.mesh = tool.commit()
	wash.material_override = _wash
	_quiet(wash)
	_on_boat.add_child(wash)

## What the wind tears off the crests.
func _make_drift() -> void:
	var m := StormAir.material(HERE + "storm_drift.gdshader")
	m.set_shader_parameter(&"noise", load(NOISE))
	_drift = MeshInstance3D.new()
	_drift.mesh = _crowd(int(2600 * float(Quality.get_value("particles"))))
	_drift.material_override = m
	_quiet(_drift)
	add_child(_drift)
	if _sea:
		_sea.share_swell(m)

func _make_lip() -> void:
	_lip = StormAir.material(HERE + "storm_lip.gdshader")
	_lip.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 45:
		for j in 29:
			tool.add_vertex(Vector3(i / 44.0, j / 28.0, 0))
	for i in 44:
		for j in 28:
			var a := i * 29 + j
			for k: int in [a, a + 1, a + 29, a + 1, a + 30, a + 29]:
				tool.add_index(k)
	var strip := MeshInstance3D.new()
	var mesh := tool.commit()
	mesh.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	strip.mesh = mesh
	strip.material_override = _lip
	_quiet(strip)
	add_child(strip)

func _make_glass() -> void:
	_glass = StormAir.material(HERE + "storm_glass.gdshader")
	_glass.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
	_glass.set_shader_parameter(&"noise", load(NOISE))
	_glass.set_shader_parameter(&"reach", REACH)
	_glass.set_shader_parameter(&"pace", PACE)
	_glass.render_priority = 20
	var panes := _boat.find_child("glass", true, false) as MeshInstance3D
	if panes:
		panes.material_override = _glass
		_quiet(panes)
	var pivots := PackedVector3Array()
	for side: String in ["wiper_l", "wiper_r"]:
		var arm := _boat.find_child(side, true, false) as Node3D
		if not arm:
			continue
		if side == "wiper_r":
			# The pane in the middle has none of its own, and it is the one we look through
			var third := arm.duplicate() as Node3D
			arm.get_parent().add_child(third)
			third.position.x = 0.0
			_wipers.append([third, arm.basis.orthonormalized()])
		_wipers.append([arm, arm.basis.orthonormalized()])
	for x: float in [-0.95, 0.0, 0.95]:
		pivots.append(Vector3(x, 2.52, 0.61 * BLADE))
	_glass.set_shader_parameter(&"pivots", pivots)

func _bulb(under: Node3D, color: Color, size: float, power: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color * power
	var dot := MeshInstance3D.new()
	dot.mesh = ball
	dot.material_override = glow
	_quiet(dot)
	under.add_child(dot)

## Her paint is wet and it is night: the inside of the bulwarks, which is what the seat sees of the foredeck, is white in the
## model and would pull the eye.
func _soak() -> void:
	var hull := _boat.find_child("hull", true, false) as MeshInstance3D
	if hull and hull.mesh.surface_get_material(0) is BaseMaterial3D:
		var dry := hull.mesh.surface_get_material(0) as BaseMaterial3D
		_hull = StormAir.material(HERE + "storm_hull.gdshader")
		_hull.set_shader_parameter(&"color_map", dry.albedo_texture)
		_hull.set_shader_parameter(&"normal_map", dry.normal_texture)
		_hull.set_shader_parameter(&"orm_map", dry.roughness_texture)
		_hull.set_shader_parameter(&"noise", load(NOISE))
		_hull.set_shader_parameter(&"foam_map", load(HERE + "sea_foam.webp"))
		hull.material_override = _hull

## The level's own moon reaches out here as well, and there is none in this sky. It is given back when we leave the sea, or are
## taken away from it.
func _no_moon() -> void:
	for light: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if light != _bolt and light.visible:
			light.hide()
			_moons.append(light)

func _moon_back() -> void:
	for light in _moons:
		if is_instance_valid(light):
			light.show()
	_moons.clear()

func _exit_tree() -> void:
	_moon_back()

func _make_lamps() -> void:
	for spec: Array in [["lamp_mast", "fff2d8"], ["lamp_port", "ff2a1c"], ["lamp_starboard", "2aff7a"], ["lamp_stern", "fff2d8"]]:
		var at := _boat.find_child(spec[0], true, false) as Node3D
		if at:
			_bulb(at, Color(spec[1]), 0.045, 5.0)
	for spec: Array in [["lamp_port", 3.0, Color(0.9, 0.05, 0.02)], ["lamp_starboard", 3.0, Color(0.05, 0.75, 0.25)], ["lamp_stern", 4.0, Color(0.9, 0.78, 0.55)],
			["lamp_deck_port", 3.0, Color(0.9, 0.68, 0.40)], ["lamp_deck_starboard", 3.0, Color(0.9, 0.68, 0.40)]]:
		var place := _boat.find_child(spec[0], true, false) as Node3D
		if place:
			_own.append([(_boat.global_transform.affine_inverse() * place.global_transform).origin, spec[1], spec[2]])
	# and the light that falls out of the wheelhouse on either side
	for side: float in [-1.7, 1.7]:
		_own.append([Vector3(side, 3.0, -1.8), 2.6, Color(0.55, 0.31, 0.12)])
	# Two lamps under the roof's edge, on the foredeck and the rain in front of it
	var fore := SpotLight3D.new()
	fore.light_color = Color("ffdfae")
	fore.light_energy = 0.42
	fore.spot_range = 9.0
	fore.spot_angle = 62.0
	fore.spot_attenuation = 1.1
	fore.light_volumetric_fog_energy = 0.0
	fore.position = Vector3(0, 3.78, -3.98)
	fore.rotation_degrees.x = -52.0
	_on_boat.add_child(fore)
	_search.light_color = Color("fff2d8")
	_search.light_energy = 10.0
	_search.spot_range = 90.0
	_search.light_specular = 0.02      # the first picture looks straight up it: its glint on the water was a white block
	_search.spot_angle = 8.0
	_search.spot_attenuation = 0.8
	_search.light_volumetric_fog_energy = 0.0
	_search.position = Vector3(0.45, 4.42, -3.42)
	_search.rotation_degrees.x = -4.5
	_on_boat.add_child(_search)
	_bolt.light_color = Color(0.70, 0.82, 1.0)
	_bolt.light_energy = 0.0
	_bolt.light_specular = 0.04
	_bolt.shadow_enabled = Quality.tier >= Quality.MEDIUM
	_bolt.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_bolt.directional_shadow_max_distance = 26.0
	_bolt.light_volumetric_fog_energy = 0.0
	_bolt.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_bolt)

# ---- what happens ------------------------------------------------------

## At every cut between the seat and the cameras outside.
func outside(on: bool) -> void:
	_glass.set_shader_parameter(&"outside", 1.0 if on else 0.0)
	# Far rain is only worth its cost where there is a whole sky of it
	_drops[2].visible = on

## While the lens comes in at the door: the panes turn from what they are from outside to what they are from the seat, and the far rain goes.
func coming_in(how: float) -> void:
	_glass.set_shader_parameter(&"outside", 1.0 - how)
	_rain[2].set_shader_parameter(&"bright", 0.42 * (1.0 - how))

static func has_take(beats: Dictionary) -> bool:
	return beats.get(&"outside", 0.0) - (beats.get(&"island", LandingSea.ISLAND) - LandingSea.ISLAND) < -20.0

## How far the rain has drawn aside for the long take, 0 to 1: from the climb astern of her until the lens is in at the door.
static func sight(t: float) -> float:
	return smoothstep(-16.0, -12.0, t) * (1.0 - smoothstep(-4.2, -2.4, t))

## False when the sea is left behind.
func indoors(on: bool) -> void:
	if not on:
		_moon_back()

## The sheet of lightning at the top of the long take: it stands long enough to read cliffs, station and jetty by, and lets go before the lighthouse comes round.
static func opening(t: float) -> float:
	return _opening(t - OPENS)

static func _opening(age: float) -> float:
	if age < 0.0 or age > 2.4:
		return 0.0
	var falter := 1.0 - 0.45 * exp(-pow((age - 0.24) / 0.07, 2.0)) - 0.18 * exp(-pow((age - 0.66) / 0.09, 2.0))
	return minf(age / 0.05, 1.0) * falter * (1.0 if age < 1.05 else exp(-(age - 1.05) / 0.22))

## The light that goes across the island's face with the strokes that show it, and a breath longer than the cloud is alight.
func rake(t: float) -> float:
	if _take and t - _late < 0.0:
		return _opening(t - _late - OPENS)
	var age := t - _late - _island
	if age < 0.0:
		return 0.0
	return maxf(_great(age), 0.16 * minf(age / 0.05, 1.0) * (1.0 - smoothstep(0.9, 2.5, age)))

## The one great stroke: it hits hard, dips, hits again more weakly, and goes out.
static func _great(age: float) -> float:
	if age < 0.0 or age > 3.0:
		return 0.0
	var first := minf(age / 0.035, 1.0) * (1.0 if age < 0.15 else exp(-(age - 0.15) / 0.055))
	var second := 0.58 * smoothstep(0.30, 0.36, age) * (1.0 if age < 0.50 else exp(-(age - 0.50) / 0.42))
	return maxf(maxf(first, second), 0.20 * exp(-age / 0.5))

## How bright the lightning is at a moment, 0 to 1.
func flash(t: float) -> float:
	return _flash(t - _late)

func _flash(t: float) -> float:
	var sum := 0.0
	for s in _strokes:
		sum = maxf(sum, _bright(s, t))
	return minf(sum, 1.0)

func _bright(s: Array, t: float) -> float:
	return _great(t - _island) if s[0] == _island else s[1] * _opening(t - OPENS) if s[0] == OPENS else _stroke(s, t)

static func _stroke(s: Array, t: float) -> float:
	var age := t - float(s[0])
	if age < 0.0 or age > s[4] * 3.0:
		return 0.0
	# Up at once, one soft falter, and then it fades: a sheet, not a flicker
	var falter := 1.0 - 0.38 * exp(-pow((age - 0.17) / 0.06, 2.0))
	var fade := 1.0 if age < 0.25 else exp(-(age - 0.25) / (s[4] * 0.42))
	return s[1] * minf(age / 0.045, 1.0) * falter * fade

## A sea over the bow, now.
func throw(t: float, hard: float, side := 0.0) -> void:
	_turn = 5 - _turn if _turn > 1 else 2
	_throws[_turn] = Vector4(t, hard, side, float(_turn) + floorf(t * 3.0))

func at(on_the_clock: float, boat: Transform3D) -> void:
	var t := on_the_clock - _late
	var step := t - _time
	_frames += 1
	if step < -1.0:
		# The clock was put back: what was thrown has not been thrown yet
		for n in _throws.size():
			_throws[n] = Vector4(-99, 0, 0, n)
		_slop = 0.0
	# The level may still be fading in its own light
	for light in _moons:
		light.visible = false
	var world := global_transform * boat
	_sky.position = boat.origin
	# Lightning
	var bright := _flash(t)
	var from := Vector3(0, 0.3, -1)
	var best := -1.0
	for s in _strokes:
		var now := _bright(s, t)
		if now > best:
			best = now
			from = Vector3(sin(deg_to_rad(s[2])), s[3], -cos(deg_to_rad(s[2]))).normalized()
		var clap: float = s[0] + s[5]
		if _time < clap and t >= clap and step < 1.0:
			var voice := Sfx.play(&"thunder", null, s[6]) as AudioStreamPlayer
			# Outside it is in the air, at the wheel it comes through the planks
			if voice and AudioServer.get_bus_index(HelmSound.BUS) >= 0:
				voice.bus = HelmSound.BUS
	StormAir.tell(&"flash", bright)
	StormAir.tell(&"flash_dir", from)
	StormAir.tell(&"rake", rake(on_the_clock))
	# The rain draws aside for the island and shuts again
	StormAir.tell(&"rain_far", lerpf(0.0044, lerpf(0.0019, 0.0011, smoothstep(OPENS - 0.7, OPENS, t) * (1.0 - smoothstep(OPENS + 1.2, OPENS + 2.6, t))), sight(t)) if _take and t < 0.0 else lerpf(0.0044, 0.0010, smoothstep(_island - 0.8, _island, t) * (1.0 - smoothstep(_island + 4.6, _island + 7.0, t)) + 0.35 * smoothstep(_island + 7.0, _island + 11.0, t)))
	_bolt.visible = bright > 0.004 or _frames < 4
	_bolt.light_energy = maxf(bright, 0.0001) * 1.5
	_bolt.global_basis = Basis.looking_at(-(from + Vector3(0, 0.35, 0)).normalized())
	# Seas
	# Those that are due have the first two places by turns, so that any moment looks as it should without what went before
	for n in 2:
		_throws[n] = Vector4(-99, 0, 0, n)
	for n in _seas.size():
		if t >= _seas[n][0] and t < _seas[n][0] + 6.0:
			_throws[n % 2] = Vector4(_seas[n][0], _seas[n][1], _seas[n][2], n)
	var lip := Vector2(-99, 0)
	for l in LIPS:
		if t >= l.x:
			lip = l
	_lip.set_shader_parameter(&"lip", lip)
	_lip.set_shader_parameter(&"from_boat", world)
	if _sea and _sea.slam(on_the_clock) > 0.45 and t - _throws[_turn].x > 2.2 and not _clear_at(t):
		throw(t, _sea.slam(on_the_clock) * 0.8, sin(t * 7.0) * 0.6)
	# The great wave's own sea wets the panes but does not fly: in the air it would show only where the wiper has just been
	var flying := _throws.duplicate()
	for n in flying.size():
		if is_equal_approx(flying[n].x, _wave + OVER):
			flying[n].y = 0.0
	_spray.set_shader_parameter(&"throws", flying)
	_spray.set_shader_parameter(&"from_boat", world)
	_wash.set_shader_parameter(&"throws", _throws)
	# and what runs off her afterwards: whole seas, and the slop of every bow that goes under
	if _hull:
		var runs := 0.0
		for w in _throws:
			if t > w.x + 0.25:
				runs = maxf(runs, w.y * smoothstep(0.25, 0.6, t - w.x) * exp(-(t - w.x - 0.6) * 0.55))
		runs = maxf(runs, lip.y * smoothstep(0.35, 0.8, t - lip.x) * exp(-maxf(t - lip.x - 0.8, 0.0) * 0.5))
		if _sea:
			_slop = maxf(_slop * exp(-clampf(step, 0.0, 5.0) * 0.8), minf(_sea.slam(on_the_clock), 1.0) * 0.8)
			runs = maxf(runs, _slop)
		_hull.set_shader_parameter(&"slosh", clampf(runs, 0.0, 1.0))
	# What reaches the glass, a moment after
	var soaked := 0.0
	var struck := -10.0
	for w in _throws:
		var lands := w.x + 0.42
		if t >= lands and t - lands < 5.0 and w.y > soaked * exp(-(t - lands)):
			soaked = w.y
			struck = lands
	_glass.set_shader_parameter(&"drench", clampf(soaked * 1.25 - 0.25, 0.0, 1.0))
	_glass.set_shader_parameter(&"drench_at", struck)
	_glass.set_shader_parameter(&"hold", BLINDS if absf(struck - FIRST_SEA - 0.42) < 0.01 else 0.10)
	# Wipers
	var lean := -REACH * cos(t * PACE)
	for arm in _wipers:
		(arm[0] as Node3D).basis = (arm[1] as Basis) * Basis(Vector3.BACK, REST - lean) * Basis.from_scale(Vector3(1, BLADE, 1))
	# Lamps
	if _sea:
		var own := []
		for l in _own:
			own.append([world * (l[0] as Vector3), l[1], l[2]])
		_sea.own_lamps(own)
	StormAir.tell(&"search_from", world * _search.position)
	StormAir.tell(&"search_dir", -(world.basis * _search.basis).z.normalized())
	StormAir.tell(&"search_on", 1.0)
	var way := Vector3(0, 0, -4)
	if _was.is_finite() and step > 0.001 and step < 0.5 and _was.distance_to(boat.origin) < 3.0:
		way = ((boat.origin - _was) / step).limit_length(9.0)
	# A drop draws its streak across the lens, and so by the speed of the lens; at a cut that says nothing
	var lens := get_viewport().get_camera_3d()
	if lens and step > 0.001 and step < 0.5:
		var flown := (lens.global_position - _eye) / step if _eye.is_finite() else way
		_flown = _flown.lerp(flown, 1.0 - exp(-12.0 * step)) if flown.length() < 60.0 else way
	if lens:
		_eye = lens.global_position
	for m in _rain:
		m.set_shader_parameter(&"lens_way", _flown)
	_was = boat.origin
	_time = t

## Nothing comes over while the island is to be seen, nor at the jetty before the wave.
func _clear_at(t: float) -> bool:
	return t > _island - 2.4 and t < _island + 6.0 or t > _approach - 1.0
