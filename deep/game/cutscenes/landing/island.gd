class_name LandingIsland extends Node3D
# What the Nellie comes to: one amber lamp first, then in a single flash the whole of it, then its lamps one by one. The
# landing and the lighthouse are the island's own; behind them stands more hill than the chart has room for.

const HERE := "res://cutscenes/landing/"
const MODEL: PackedScene = preload("res://models/setpieces/island.glb")
const NOISE := "res://world/textures/noise/noise.webp"
const ROCK := "res://world/textures/rock_strata/"
## Radians a second, and where the lamp looks at the start. It has two lenses, back to back.
const TURN := 0.60
const FIRST := 1.33
const REACH := 420.0
## Until the cut to the berth the landing is shown turned about its middle by this much, radians: that puts the jetty dead ahead of
## the course she steers, and opens the gap in the rock before the station's long house. It also lies further off, for sea past both
## its shores. The mountain is not turned.
const SHOWN := 0.524
const SHOWN_AT := Vector3(-4, 0, -45)
## Where the deck of the jetty is, and the lamps along it, the outermost first: x, z, and which way the arm reaches.
const DECK := 3.1
const POSTS: Array[Vector3] = [Vector3(-13.4, 109.4, 1.0), Vector3(-13.4, 98.5, 1.0)]

## [node, material, power, when it is first made out, seconds to come up, height of its place]
var _lamps: Array[Array] = []
var _paint: Array[ShaderMaterial] = []
var _land: Array[MeshInstance3D] = []
var _yards: Array[OmniLight3D] = []
var _beacon: Node3D
var _spot := SpotLight3D.new()
var _sea: LandingSea
var _lit: OmniLight3D
var _end: OmniLight3D
var _beams: Array[ShaderMaterial] = []
var _hill: MeshInstance3D
var _posts: Array[Node3D] = []
var _surf := MeshInstance3D.new()
var _jetty: ShaderMaterial
var _island := LandingSea.ISLAND
var _approach := 49.5
var _wave := 56.5
var _stood: Array[Array] = []
var _take := false
var _late := 0.0
var _frames := 0
var _stone: Array[ShaderMaterial] = []
## Seconds before the wave: the ground gives one stroke, and what stands on the jetty shudders with it, once, all together, while
## the water is still quiet. It is the first sign of something the player learns of much later; let it pass for weather.
const STROKE := -2.4
const SHUDDER := 0.045
## From when to when its outline comes through the rain on the way in.
const DIM := Vector2(24.0, 33.0)

func build(scene: Node3D, beats: Dictionary) -> void:
	for s in scene.find_children("*", "LandingSea", true, false):
		_sea = s
	_late = beats.get(&"island", LandingSea.ISLAND) - LandingSea.ISLAND
	_approach = beats.get(&"approach", 49.5 + _late) - _late
	_wave = beats.get(&"wave", 56.5 + _late) - _late
	_take = LandingStorm.has_take(beats)
	var land: Node3D = MODEL.instantiate()
	add_child(land)
	land.rotation_degrees.y = -90.0
	for part: MeshInstance3D in land.find_children("*", "MeshInstance3D", true, false):
		var was := part.mesh.surface_get_material(0) as BaseMaterial3D
		var m := _rock()
		m.set_shader_parameter(&"color_map", was.albedo_texture)
		m.set_shader_parameter(&"normal_map", was.normal_texture)
		if was.emission_texture:
			m.set_shader_parameter(&"emit_map", was.emission_texture)
			_paint.append(m)
		if part.name == &"station":
			m.set_shader_parameter(&"house", 1.0)
		if part.name == &"jetty":
			_jetty = m
		part.material_override = m
		_land.append(part)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# The rest of the hill, which goes up into the cloud
	var hill := MeshInstance3D.new()
	hill.mesh = _back()
	var m := _rock("island_hill")
	m.render_priority = -50
	hill.material_override = m
	hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hill)
	_land.append(hill)
	_hill = hill
	_light_up(land)
	_make_windows()
	_make_beam(land)
	_make_surf()
	for post in POSTS:
		_make_post(post)

## The mountain behind the landing: one summit off the middle, a long shoulder to the left of it, and to the right it falls away so
## that the lighthouse stands against the sky. Worn into ledges, each about as high as the last.
static func _back() -> ArrayMesh:
	const ACROSS := 170
	const DEEP := 92
	var broad := FastNoiseLite.new()
	broad.seed = 7
	broad.frequency = 0.011
	broad.fractal_octaves = 3
	var sharp := FastNoiseLite.new()
	sharp.seed = 21
	sharp.frequency = 0.021
	sharp.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	sharp.fractal_octaves = 4
	var points := PackedVector3Array()
	points.resize((ACROSS + 1) * (DEEP + 1))
	for i in ACROSS + 1:
		var x := lerpf(-172.0, 150.0, float(i) / ACROSS)
		var peak := 78.0 * exp(-pow((x + 22.0) / (66.0 if x > -22.0 else 74.0), 2.0)) + 34.0 * exp(-pow((x + 98.0) / 40.0, 2.0)) + 18.0
		peak *= smoothstep(150.0, 96.0, x) * smoothstep(-172.0, -128.0, x)
		var spine := -128.0 + 22.0 * broad.get_noise_1d(x * 1.4)
		for j in DEEP + 1:
			# Closer together on the side that is seen
			var z := lerpf(-34.0, -270.0, pow(float(j) / DEEP, 1.35))
			var off := (z - spine) / 88.0 if z > spine else (spine - z) / 130.0
			var y := peak * pow(maxf(1.0 - off * off * 0.98, 0.0), 1.25)
			var crag := minf(sharp.get_noise_2d(x * 0.62, z * 0.40), 0.55)
			y += (crag * 0.5 + 0.12) * 25.0 * smoothstep(4.0, 70.0, y) + broad.get_noise_2d(x * 2.3, z * 2.3) * 11.0 * smoothstep(0.0, 30.0, y)
			# Not at the very top, where a ledge would stand up as a horn
			var worn := 1.0 - smoothstep(62.0, 84.0, y)
			var step := y / 10.5 + broad.get_noise_2d(x, z) * 0.8
			y += (smoothstep(0.35, 0.95, step - floorf(step)) - (step - floorf(step))) * 10.5 * 0.55 * worn
			points[i * (DEEP + 1) + j] = Vector3(x, y - 9.0, z)
	var normals := PackedVector3Array()
	normals.resize(points.size())
	var index := PackedInt32Array()
	for i in ACROSS + 1:
		for j in DEEP + 1:
			var along := points[mini(i + 1, ACROSS) * (DEEP + 1) + j] - points[maxi(i - 1, 0) * (DEEP + 1) + j]
			var back := points[i * (DEEP + 1) + mini(j + 1, DEEP)] - points[i * (DEEP + 1) + maxi(j - 1, 0)]
			normals[i * (DEEP + 1) + j] = along.cross(back).normalized() * -1.0 if along.cross(back).y < 0.0 else along.cross(back).normalized()
			if i < ACROSS and j < DEEP:
				var a := i * (DEEP + 1) + j
				index.append_array([a, a + 1, a + DEEP + 1, a + 1, a + DEEP + 2, a + DEEP + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _make_surf() -> void:
	_surf.mesh = LandingStorm._crowd(768)
	var m := StormAir.material(HERE + "island_surf.gdshader")
	m.set_shader_parameter(&"sheets", load(HERE + "spray.webp"))
	m.set_shader_parameter(&"shore", LandingSea._table([LandingSea.SHORE], 200.0))
	_surf.material_override = m
	_surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surf)

## A post on the edge of the deck with an arm and a shaded lamp: the model has none out here.
func _make_post(at: Vector3) -> void:
	var tar := StandardMaterial3D.new()
	tar.albedo_color = Color(0.050, 0.042, 0.036)
	tar.roughness = 0.42
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.030, 0.034, 0.036)
	iron.metallic = 0.6
	iron.roughness = 0.38
	var post := Node3D.new()
	add_child(post)
	_posts.append(post)
	post.position = Vector3(at.x, DECK, at.y)
	var put := func(mesh: Mesh, m: Material, where: Vector3, turn := Vector3.ZERO) -> void:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = m
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.add_child(part)
		part.position = where
		part.rotation = turn
	var pole := CylinderMesh.new()
	pole.top_radius = 0.085
	pole.bottom_radius = 0.12
	pole.height = 5.3
	pole.radial_segments = 10
	pole.rings = 1
	var side := -at.z * 0.62
	put.call(pole, tar, Vector3(side, 2.35, 0))
	var arm := CylinderMesh.new()
	arm.top_radius = 0.026
	arm.bottom_radius = 0.026
	arm.height = 0.78
	arm.radial_segments = 8
	put.call(arm, iron, Vector3(side * 0.42, 4.78, 0), Vector3(0, 0, PI / 2))
	put.call(arm, iron, Vector3(side * 0.62, 4.58, 0), Vector3(0, 0, -at.z * 0.95))
	var hood := CylinderMesh.new()
	hood.top_radius = 0.05
	hood.bottom_radius = 0.235
	hood.height = 0.15
	hood.radial_segments = 16
	hood.cap_bottom = false
	put.call(hood, iron, Vector3(0, 4.68, 0))

func _shudder(age: float) -> void:
	if not _stood:
		for node: Node3D in [_posts[0], _posts[1], _lamps[0][0], _lamps[1][0], _lamps[2][0], _end, _lit]:
			_stood.append([node, node.position])
	var by := sin(age * TAU * 8.0) * SHUDDER * minf(age / 0.04, 1.0) * exp(-age * 5.0) if age > 0.0 and age < 1.0 else 0.0
	for s in _stood:
		(s[0] as Node3D).position = (s[1] as Vector3) + Vector3(by, by * 0.35, by * 0.5)

func _rock(shader := "island") -> ShaderMaterial:
	var m := StormAir.material(HERE + shader + ".gdshader")
	m.set_shader_parameter(&"rock", load(ROCK + "albedo.webp"))
	m.set_shader_parameter(&"rock_nrh", load(ROCK + "nrh.webp"))
	m.set_shader_parameter(&"noise", load(NOISE))
	_stone.append(m)
	return m

func _lamp(at: Vector3, color: Color, size: float, power: float, first: float, over: float) -> Node3D:
	var m := StormAir.material(HERE + "island_lamp.gdshader")
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"size", size)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.material_override = m
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 60.0
	add_child(quad)
	quad.position = at
	_lamps.append([quad, m, power, first, over, color])
	return quad

func _light_up(land: Node3D) -> void:
	var amber := Color("ffb45c")
	var place := func(name_: String) -> Vector3:
		return to_local((land.find_child(name_, true, false) as Node3D).global_position)
	# The one that can be seen from far off stands on the end of the jetty; the others come out of the rain behind it
	_lamp(Vector3(-13.4, 7.6, 109.4), amber, 0.075, 1.5, 27.0, 6.0)
	_lamp(place.call("lamp_jetty"), amber, 0.075, 1.1, _approach - 6.0, 2.5)
	_lamp(Vector3(-13.4, 7.6, 98.5), amber, 0.075, 1.0, _approach - 5.0, 2.0)
	_lamp(place.call("lamp_yard_1"), Color("ffc983"), 0.22, 1.7, _island + 0.08, 0.15)
	_lamp(place.call("lamp_yard_2"), Color("ffc983"), 0.22, 1.7, _island + 0.08, 0.15)
	_lamp(place.call("lamp_mast"), Color("ff3a22"), 0.20, 0.7, _approach - 6.0, 3.0)
	_lit = OmniLight3D.new()
	_lit.light_color = amber
	_lit.light_energy = 4.0
	_lit.omni_range = 26.0
	_lit.light_volumetric_fog_energy = 0.0
	add_child(_lit)
	_lit.position = place.call("lamp_jetty")
	# The lamp at the end of the jetty, which is close by when she lies alongside: on the piles, and on her bow
	var end := OmniLight3D.new()
	end.light_color = amber
	end.light_energy = 5.0
	end.omni_range = 20.0
	end.light_specular = 0.2       # or the varnish under the window takes the eye off the jetty
	end.shadow_enabled = true      # or it would shine through the wheelhouse roof
	end.light_volumetric_fog_energy = 0.0
	add_child(end)
	_end = end
	end.position = Vector3(-13.4, 7.5, 109.4)
	for name_: String in ["lamp_yard_1", "lamp_yard_2"]:
		var yard := OmniLight3D.new()
		yard.light_color = Color("ffc983")
		yard.light_energy = 2.5
		yard.omni_range = 30.0
		yard.light_volumetric_fog_energy = 0.0
		add_child(yard)
		_yards.append(yard)
		yard.position = place.call(name_)

## A lamp behind some of the panes the model has: the long house and the red shed, through the gap in the rock, and the tower,
## whose own panes lie just inside its wall. [middle of the pane, turned by, size]
func _make_windows() -> void:
	var m := StormAir.material(HERE + "island_window.gdshader")
	_paint.append(m)
	for pane: Array in [[Vector3(-6.56, 23.48, 48.17), 6.0, Vector2(1.4, 1.4)], [Vector3(-2.08, 23.48, 47.70), 6.0, Vector2(1.4, 1.4)],
			[Vector3(-2.08, 19.88, 47.70), 6.0, Vector2(1.4, 1.4)],
			[Vector3(-6.56, 19.88, 48.17), 6.0, Vector2(1.4, 1.4)], [Vector3(-0.91, 19.77, 65.63), 6.0, Vector2(1.4, 1.4)],
			[Vector3(95.48, 28.4, 62.91), -10.0, Vector2(0.7, 1.1)], [Vector3(95.10, 33.2, 62.44), -20.0, Vector2(0.7, 1.1)]]:
		var quad := MeshInstance3D.new()
		quad.mesh = QuadMesh.new()
		(quad.mesh as QuadMesh).size = pane[2]
		quad.material_override = m
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(quad)
		var turn := Basis(Vector3.UP, deg_to_rad(pane[1]))
		quad.transform = Transform3D(turn, (pane[0] as Vector3) + turn * Vector3(0, 0, 0.07))
		_land.append(quad)

func _make_beam(land: Node3D) -> void:
	_beacon = land.find_child("lamp_lighthouse", true, false)
	var strip := PackedVector3Array()
	var index := PackedInt32Array()
	for i in 49:
		strip.append(Vector3(-1, i / 48.0, 0))
		strip.append(Vector3(1, i / 48.0, 0))
		if i:
			var a := i * 2
			index.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = strip
	arrays[Mesh.ARRAY_INDEX] = index
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ribbon.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	for way: float in [1.0, -1.0]:
		var m := StormAir.material(HERE + "island_beam.gdshader")
		m.set_shader_parameter(&"noise", load(NOISE))
		m.set_shader_parameter(&"way", way)
		_beams.append(m)
		var node := MeshInstance3D.new()
		node.mesh = ribbon
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	var lens := _lamp(to_local(_beacon.global_position), Color("fff0c8"), 0.55, 1.6, -20.0, 1.0)
	((lens as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"beacon", 1.0)
	# The light itself, for the moment it goes over the boat and through the wheelhouse
	_spot.light_color = Color("ffeec4")
	_spot.spot_range = REACH
	_spot.spot_angle = 3.2
	_spot.spot_attenuation = 0.35
	_spot.shadow_enabled = Quality.tier >= Quality.MEDIUM
	_spot.light_volumetric_fog_energy = 0.0
	_spot.light_specular = 0.01        # its glint on the water was a white block for a frame or two; the lamp's streak does that work
	add_child(_spot)

## Where the light looks, radians, 0 is -Z.
func beam_yaw(t: float) -> float:
	return FIRST - t * TURN

func at(on_the_clock: float, eye: Vector3) -> void:
	var t := on_the_clock - _late
	_frames += 1
	var by := SHOWN if t < _approach else 0.0
	transform = Transform3D(Basis(Vector3.UP, by), SHOWN_AT if t < _approach else Vector3.ZERO)
	_hill.transform = Transform3D(Basis(Vector3.UP, -by), Vector3.ZERO)
	StormAir.tell(&"shore_from", Vector2(position.x, position.z))
	StormAir.tell(&"shore_turn", by)
	var from := _beacon.global_position
	# From high up in the long take it is there: a dark bulk, with what lights it has
	var sight := LandingStorm.sight(t) if _take else 0.0
	var here := (get_parent() as Node3D).global_transform * eye
	var flat := Vector3.FORWARD.rotated(Vector3.UP, beam_yaw(t))
	# It dips to the sea a little way out, and lies on the water beyond the boat
	var dir := (flat + Vector3.DOWN * 0.085).normalized()
	StormAir.tell(&"beam_from", from)
	StormAir.tell(&"beam_dir", dir)
	StormAir.tell(&"beam_on", 1.0)
	var to := (here - from).normalized()
	var near := maxf(Vector2(flat.x, flat.z).normalized().dot(Vector2(to.x, to.z).normalized()), -Vector2(flat.x, flat.z).normalized().dot(Vector2(to.x, to.z).normalized()))
	var looks := smoothstep(0.990, 0.9995, near)
	_spot.global_position = from
	_spot.look_at(from + (Vector3(flat.x, 0, flat.z) * signf(flat.dot(to)) * Vector2(to.x, to.z).length() + Vector3(0, lerpf(to.y, -0.09, sight), 0)))
	# In the long take she is further out than it reaches later on
	_spot.spot_range = lerpf(REACH, 640.0, sight)
	_spot.light_energy = 9.0 * maxf(looks, 0.0001) * (1.0 + 2.0 * sight)
	_spot.visible = looks > 0.0 or _frames < 4
	var glow := []
	for l in _lamps:
		var up := maxf(smoothstep(l[3], l[3] + l[4], t), sight * 0.55 if (l[5] as Color).g < 0.3 or l[3] == _island + 0.08 else sight * 1.6 if l[3] == 27.0 else 0.0)
		(l[1] as ShaderMaterial).set_shader_parameter(&"power", l[2] * up)
		(l[0] as Node3D).visible = up > 0.0 or _frames < 4
		# The yard's and the mast's are too far back to lie on the water
		if up > 0.0 and (l[0] as Node3D).position.z > 80.0 or l[3] < 0.0:
			glow.append([transform * (l[0] as Node3D).position, 150.0, l[5] * up * l[2] * (0.25 + lerpf(0.7, 3.5, sight) * looks if l[3] < 0.0 else 1.0 + 0.8 * sight)])
	if _sea:
		_sea.reflect(glow)
	var window := smoothstep(_island, _island + 0.04, t) * 0.7 * (1.0 + 0.5 * exp(-maxf(t - _island, 0.0) / 0.6)) + smoothstep(_approach, _approach + 3.0, t) * 0.2 + sight * (0.65 + 0.7 * LandingStorm.opening(t))
	for m in _paint:
		m.set_shader_parameter(&"windows", window)
	# Far off, wet planks and posts have to stand out from the rock behind them
	_jetty.set_shader_parameter(&"pale", 1.0 if t < _approach else 0.0)
	_end.visible = t > _island or _frames < 4
	var whole := maxf(smoothstep(_island + 0.8, _island + 1.1, t), sight)
	for m in _beams:
		m.set_shader_parameter(&"whole", whole)
	_lit.visible = t > _approach - 1.0 or _frames < 4
	for yard in _yards:
		yard.visible = _lit.visible
	# Before the flash there is nothing there at all but one lamp and a beam. The first moments are for the shaders.
	var known := 1.0 if t >= _island else smoothstep(0.0, 0.6, sight)
	StormAir.tell(&"known", known)
	StormAir.tell(&"bulk", sight)
	_surf.visible = known > 0.0 or _frames < 4
	# Once seen it is not lost again: when she comes near, something dark stands behind the lamps before the lightning says what
	var dim := 0.0
	if _take and t < _island:
		dim = smoothstep(DIM.x, DIM.y, t)
		for m in _stone:
			m.set_shader_parameter(&"known", maxf(known, dim))
	for m in _stone:
		m.set_shader_parameter(&"dim", 1.0 if dim > 0.0 else 0.0)
	_shudder(t - _wave - STROKE)
	for post in _posts:
		post.visible = known > 0.0 or _frames < 4
	for part in _land:
		part.visible = maxf(known, dim) > 0.0 or _frames < 4
