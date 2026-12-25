class_name LandingIsland extends Node3D
# What the Nellie comes to: one amber lamp first, then in a single flash the whole of it, then its lamps one by one. The
# landing and the lighthouse are the island's own; behind them stands more hill than the chart has room for.

const HERE := "res://cutscenes/landing/"
const MODEL: PackedScene = preload("res://models/setpieces/island.glb")
const NOISE := "res://world/textures/noise/noise.webp"
const ROCK := "res://world/textures/rock_strata/"
## Radians a second, and where the lamp looks at the start. It has two lenses, back to back.
const TURN := 0.60
const FIRST := 0.55
const REACH := 420.0
## Until the sea on the glass hides the change, the landing is shown turned (radians), moved and a little larger than it is: from the
## course she steers, that brings the gap in the rock before the station's long house, and the jetty lies across the view and not
## end on. The hill stays.
const SHOWN := 0.524
const SHOWN_AT := Vector3(-40, 0, 0)
const SHOWN_SIZE := 1.3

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
var _jetty: ShaderMaterial
var _island := 36.0
var _approach := 51.0

func build(scene: Node3D, beats: Dictionary) -> void:
	for s in scene.find_children("*", "LandingSea", true, false):
		_sea = s
	_island = beats.get(&"island", 36.0)
	_approach = beats.get(&"approach", 51.0)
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

## One long back of rock behind the landing, a kilometre from end to end, smoother than a hill ought to be and scored from top
## to foot at almost even distances.
static func _back() -> ArrayMesh:
	const ACROSS := 250
	const UP := 56
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.011
	noise.fractal_octaves = 4
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ACROSS + 1:
		var x := lerpf(-820.0, 560.0, float(i) / ACROSS)
		# Falls away behind the lighthouse, so that its edge comes into the glass there and leaves it over the landing
		var arch := (1.0 - 0.82 * smoothstep(-60.0, 330.0, x)) * lerpf(1.0, 0.45, smoothstep(-120.0, -700.0, x)) * (1.0 - smoothstep(430.0, 560.0, x))
		var score := pow(0.5 + 0.5 * cos((x + 14.0 * noise.get_noise_1d(x * 0.7)) * TAU / 74.0), 3.0)
		for j in UP + 1:
			var s := float(j) / UP
			# Steep at the foot, over into a slope, then a long round back
			var rise := 1.0 - pow(1.0 - s, 2.3)
			var y := -14.0 + 300.0 * arch * rise
			var z := -96.0 - 60.0 * (1.0 - arch) - 330.0 * pow(s, 1.55)
			var rough := noise.get_noise_3d(x, y * 1.6, z)
			z -= (score * 26.0 * (1.0 - s * 0.55) + rough * 30.0) * (0.35 + 0.65 * arch)
			y += rough * 9.0 * s
			tool.set_uv(Vector2(x, y) * 0.01)
			tool.add_vertex(Vector3(x, y, z))
	for i in ACROSS:
		for j in UP:
			var a := i * (UP + 1) + j
			for k: int in [a, a + 1, a + UP + 1, a + 1, a + UP + 2, a + UP + 1]:
				tool.add_index(k)
	tool.generate_normals()
	return tool.commit()

func _rock(shader := "island") -> ShaderMaterial:
	var m := StormAir.material(HERE + shader + ".gdshader")
	m.set_shader_parameter(&"rock", load(ROCK + "albedo.webp"))
	m.set_shader_parameter(&"rock_nrh", load(ROCK + "nrh.webp"))
	m.set_shader_parameter(&"noise", load(NOISE))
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
	_lamp(Vector3(-13.4, 7.6, 109.4), amber, 0.20, 1.5, 17.0, 9.0)
	_lamp(place.call("lamp_jetty"), amber, 0.18, 1.1, _approach - 4.5, 2.5)
	_lamp(Vector3(-13.4, 7.4, 98.5), amber, 0.18, 1.0, _approach - 3.0, 2.0)
	_lamp(place.call("lamp_yard_1"), Color("ffc983"), 0.22, 1.7, _island + 0.08, 0.15)
	_lamp(place.call("lamp_yard_2"), Color("ffc983"), 0.22, 1.7, _island + 0.08, 0.15)
	_lamp(place.call("lamp_mast"), Color("ff3a22"), 0.20, 0.7, _approach - 5.0, 3.0)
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
	_spot.light_specular = 0.3
	add_child(_spot)

## Where the light looks, radians, 0 is -Z.
func beam_yaw(t: float) -> float:
	return FIRST - t * TURN

func at(t: float, eye: Vector3) -> void:
	var by := SHOWN if t < _approach else 0.0
	var far := t < _approach
	var size := SHOWN_SIZE if far else 1.0
	transform = Transform3D(Basis(Vector3.UP, by).scaled(Vector3.ONE * size), SHOWN_AT if far else Vector3.ZERO)
	_hill.transform = transform.affine_inverse()
	var from := _beacon.global_position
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
	_spot.look_at(from + (Vector3(flat.x, 0, flat.z) * signf(flat.dot(to)) * Vector2(to.x, to.z).length() + Vector3(0, to.y, 0)))
	_spot.light_energy = 9.0 * maxf(looks, 0.0001)
	_spot.visible = looks > 0.0 or t < 0.3
	var glow := []
	for l in _lamps:
		var up := smoothstep(l[3], l[3] + l[4], t)
		(l[1] as ShaderMaterial).set_shader_parameter(&"power", l[2] * up)
		(l[0] as Node3D).visible = up > 0.0 or t < 0.3
		# The yard's and the mast's are too far back to lie on the water
		if up > 0.0 and (l[0] as Node3D).position.z > 80.0 or l[3] < 0.0:
			glow.append([transform * (l[0] as Node3D).position, 150.0, l[5] * up * l[2] * (0.25 + 5.0 * looks if l[3] < 0.0 else 1.0)])
	if _sea:
		_sea.reflect(glow)
		_sea.turn_shore(by, position, size)
	var window := smoothstep(_island, _island + 0.2, t) * 0.7 + smoothstep(_approach, _approach + 3.0, t) * 0.2 
	for m in _paint:
		m.set_shader_parameter(&"windows", window)
	_end.light_energy = 5.0 * (1.0 - 0.9 * smoothstep(_approach - 0.4, _approach, t) * (1.0 - smoothstep(_approach, _approach + 0.7, t)))
	# Far off, wet planks and posts have to stand out from the rock behind them
	_jetty.set_shader_parameter(&"pale", 1.0 if far else 0.0)
	_end.visible = t > _island or t < 0.3
	var whole := smoothstep(_island + 0.8, _island + 1.1, t)
	for m in _beams:
		m.set_shader_parameter(&"whole", whole)
	# One lamp is to be found again behind the water on the glass
	var far_one := (transform * Vector3(-13.4, 7.6, 109.4) - eye).normalized()
	var near_one := (Vector3(-13.2, 7.6, 86.9) - eye).normalized()
	StormAir.tell(&"guide", (get_parent() as Node3D).global_basis * far_one.slerp(near_one, smoothstep(_approach - 0.3, _approach + 0.3, t)))
	_lit.visible = t > _approach - 1.0 or t < 0.3
	for yard in _yards:
		yard.visible = _lit.visible
	# Before the flash there is nothing there at all but one lamp and a beam. The first moments are for the shaders.
	var known := 1.0 if t >= _island else 0.0
	StormAir.tell(&"known", known)
	for part in _land:
		part.visible = known > 0.0 or t < 0.3
