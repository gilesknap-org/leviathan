extends Staging
# The Nellie comes in, half an hour before the game begins. A set of its own far out at sea, clear of the level:
# the boat's bow is -Z, the island lies at the middle with its landing towards +Z, the water is at 0.
# Marlow has no body yet, so the camera sits where Marlow sits and never shows the helm seat.

const NELLIE: PackedScene = preload("res://models/setpieces/nellie.glb")
const ISLAND: PackedScene = preload("res://models/setpieces/island.glb")
const FAR_OUT := Vector3(0, 0, 3000)
## Where the cable is made fast, on the end of the jetty.
const POST := Vector3(-14.0, 3.42, 108.6)
const BOW := Vector3(0, 2.75, -6.7)
const BEAM := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D ramp;
void fragment() {
	float middle = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(1.0, 0.93, 0.75);
	ALPHA = texture(ramp, UV).a * middle * middle * 0.16;
}"""

## Goes where the boat goes, level; the boat itself rolls on it.
var _track := Node3D.new()
var _boat: Node3D
var _tully: Actor
var _island: Node3D
var _air: Environment
var _legs: Array[Array] = []
var _swing := 0.0
var _rough := 1.0
var _wipers: Array[Array] = []
var _wheel: Node3D
var _wheel_was: Basis
var _outside: Array[Node3D] = []
var _inside: Array[Node3D] = []
var _beam := Node3D.new()
var _beacon: StandardMaterial3D
var _cable := MeshInstance3D.new()
var _loose := -1.0
var _far := 600.0

func _direct() -> void:
	position = FAR_OUT
	pauses = {&"land_15": 5.6}
	tail = 1.3
	_set_sea()
	_set_island()
	_set_boat()
	_far = _camera.far
	_camera.far = 1500.0
	_camera.environment = _air
	loop(&"radio_hiss", _boat.find_child("radio", true, false), -4.0)
	loop(&"sea", _track, -4.0)
	var engine := loop(&"boat_engine", _boat) as AudioStreamPlayer3D

	# A small light on a great deal of water, and somebody's voice.
	_legs.append([0.0, Vector3(-6, 0, 430), Vector3(-6, 0, 385), on(&"land_02")])
	shot(0.0, Vector3(15, 2.6, 31), Vector3(-1.5, 4.0, -20), {to = Vector3(10.5, 3.3, 24), look_to = Vector3(0, 5.5, -30), fov = 40.0, ride = _track, ease = 1.0})
	sound(1.2, &"thunder", null, -8.0)
	# Nineteen times. Tully listens beside the set.
	var cabin := on(&"land_02", -1.0)
	act(cabin, _indoors.bind(true))
	shot(cabin, Vector3(0.74, 2.98, -1.3), Vector3(-0.75, 2.68, -2.3), {to = Vector3(0.46, 2.94, -1.42), look_to = Vector3(-0.74, 2.7, -2.2), fov = 44.0, fov_to = 38.0, focus = 1.6, ride = _boat})
	act(on(&"land_03", -0.4), _turn.bind(-38.0))
	# What is on file, by the chart lamp.
	var file := on(&"land_06", -0.5)
	act(file, func() -> void: _tully.rotation_degrees.y = -16.0)
	shot(file, Vector3(0.14, 3.0, -3.06), Vector3(-0.82, 2.66, -1.6), {to = Vector3(-0.06, 2.93, -2.94), look_to = Vector3(-0.8, 2.7, -1.6), fov = 42.0, fov_to = 37.0, focus = 1.5, ride = _boat})
	act(on(&"land_09", -0.2), _turn.bind(-34.0))
	# The island, through the glass.
	var glass := on(&"land_10", -1.5)
	_legs.append([glass, Vector3(-13, 0, 222), Vector3(-14, 0, 160), after(&"land_14", 1.0)])
	act(glass, _to_window)
	shot(glass, Vector3(0.42, 3.12, -1.05), Vector3(-0.2, 2.86, -5.0), {to = Vector3(0.36, 3.1, -1.3), look_to = Vector3(-0.16, 2.92, -5.0), fov = 52.0, fov_to = 47.0, ride = _boat})
	act(on(&"land_10", 0.9), func() -> void: _tully.play(&"point"))
	# Half an hour later, alongside, or nearly.
	fade(after(&"land_14", 0.3), 0.6, 0.5, 0.6)
	var jetty := after(&"land_14", 1.1)
	_legs.append([jetty, Vector3(-9.3, 0, 119.0), Vector3(-9.6, 0, 118.4), on(&"land_15", -0.7)])
	act(jetty, _alongside)
	shot(jetty, Vector3(-21.5, 3.3, 124.5), Vector3(-11.4, 3.6, 113.5), {to = Vector3(-20.6, 3.2, 122.9), look_to = Vector3(-11.8, 3.5, 112.5), fov = 50.0, ease = 1.0})
	sound(jetty + 1.8, &"metal_groan", null, -2.0)
	sound(jetty + 3.4, &"thunder", null, 0.0)
	act(on(&"land_15", -0.7), _part)
	sound(on(&"land_15", 0.9), &"metal_groan", null, 2.0)
	# She strikes, and that is all anybody sees of it.
	sound(after(&"land_15", 0.1), &"rockfall", null, 4.0)
	sound(after(&"land_15", 0.16), &"pipe_burst", null, 2.0)
	act(after(&"land_15", 0.16), engine.stop)
	fade(after(&"land_15", 0.18), 0.06, 30.0, 0.0)

func _settle() -> void:
	_camera.far = _far
	_camera.environment = null

# ---- the set -----------------------------------------------------------

func _set_sea() -> void:
	_air = get_world_3d().environment.duplicate()
	_air.sdfgi_enabled = false
	_air.fog_density = 0.0016
	var water: ShaderMaterial = WorldMaterials.make("sea")
	water.set_shader_parameter(&"swell", 0.55)
	water.set_shader_parameter(&"foam_width", 0.35)
	for spread: Vector3 in [Vector3(260, 170, 0.0), Vector3(2600, 120, -0.9)]:
		var plane := PlaneMesh.new()
		plane.size = Vector2(spread.x, spread.x)
		plane.subdivide_width = int(spread.y)
		plane.subdivide_depth = int(spread.y)
		var sheet := MeshInstance3D.new()
		sheet.mesh = plane
		sheet.material_override = water
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position.y = spread.z
		sheet.extra_cull_margin = 4.0
		(_track if spread.x < 1000.0 else self as Node3D).add_child(sheet)

func _set_island() -> void:
	_island = ISLAND.instantiate()
	add_child(_island)
	_island.rotation_degrees.y = -90.0
	for spec: Array in [["lamp_jetty", "ffcf8a", 9.0, 26.0], ["lamp_yard_1", "ffcf8a", 12.0, 34.0], ["lamp_yard_2", "ffcf8a", 12.0, 34.0], ["lamp_mast", "ff3a22", 3.0, 16.0]]:
		var at := _island.find_child(spec[0], true, false) as Node3D
		if at:
			lamp(Vector3.ZERO, Color(spec[1]), spec[2], spec[3], at)
			_bulb(at, Color(spec[1]), 0.22, 14.0)
	var tower := _island.find_child("lamp_lighthouse", true, false) as Node3D
	if not tower:
		return
	tower.add_child(_beam)
	_beacon = _bulb(tower, Color("fff0c8"), 0.8, 3.0)
	var light := SpotLight3D.new()
	light.light_color = Color("fff0c8")
	light.light_energy = 60.0
	light.spot_range = 420.0
	light.spot_angle = 6.0
	light.spot_attenuation = 0.4
	_beam.add_child(light)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.7
	cone.bottom_radius = 9.0
	cone.height = 260.0
	cone.radial_segments = 24
	cone.cap_top = false
	cone.cap_bottom = false
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.5])
	ramp.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	ramp.fill_to = Vector2(0, 1)
	var haze := ShaderMaterial.new()
	haze.shader = Shader.new()
	haze.shader.code = BEAM
	haze.set_shader_parameter(&"ramp", ramp)
	var shaft := MeshInstance3D.new()
	shaft.mesh = cone
	shaft.material_override = haze
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.rotation_degrees.x = 90.0
	shaft.position.z = -130.0
	_beam.add_child(shaft)

func _set_boat() -> void:
	add_child(_track)
	_boat = NELLIE.instantiate()
	_track.add_child(_boat)
	for hidden: String in ["searchlight_beam"]:
		var node := _boat.find_child(hidden, true, false) as Node3D
		if node:
			node.hide()
	for side: String in ["wiper_l", "wiper_r"]:
		var arm := _boat.find_child(side, true, false) as Node3D
		_wipers.append([arm, arm.basis])
	_wheel = _boat.find_child("wheel", true, false)
	_wheel_was = _wheel.basis
	# Low, so that the dark outside can be seen: one tired bulb, the chart lamp, the two sets.
	lamp(Vector3(0, 3.42, -1.85), Color("ffb066"), 0.14, 3.2, _boat)
	lamp(Vector3(-1.1, 2.86, -1.05), Color("ffc27a"), 0.6, 1.7, _boat)
	lamp(Vector3(-0.14, 2.66, -2.45), Color("4dffa8"), 0.32, 1.5, _boat)
	lamp(Vector3(-0.8, 2.66, -2.5), Color("ffb45a"), 0.2, 1.0, _boat)
	for spec: Array in [["lamp_mast", "fff2d8", 1.6, 9.0], ["lamp_port", "ff2a1c", 1.4, 5.0], ["lamp_starboard", "2aff7a", 1.2, 5.0], ["lamp_stern", "fff2d8", 1.0, 5.0],
			["lamp_deck_port", "ffe2b4", 3.0, 8.0], ["lamp_deck_starboard", "ffe2b4", 3.0, 8.0]]:
		var at := _boat.find_child(spec[0], true, false) as Node3D
		if at:
			_outside.append(lamp(Vector3.ZERO, Color(spec[1]), spec[2], spec[3], at))
			_bulb(at, Color(spec[1]), 0.05, 10.0)
	var search := SpotLight3D.new()
	search.light_color = Color("fff4de")
	search.light_energy = 26.0
	search.spot_range = 130.0
	search.spot_angle = 9.0
	search.spot_attenuation = 0.7
	search.light_volumetric_fog_energy = 2.2
	search.position = Vector3(0.45, 4.4, -3.4)
	search.rotation_degrees.x = -4.0
	_boat.add_child(search)
	_tully = actor(TULLY, Vector3(-0.72, 1.93, -1.8), 0.0, &"tully", _boat)
	_tully.settle_into(&"sit", 0.0)
	# Rain: all round when we are out in it, only beyond the glass when we are not.
	var rain := WorldEffect.new()
	rain.kind = "rain"
	rain.size = Vector3(900, 80, 900)
	rain.position = Vector3(0, 0, 250)
	add_child(rain)
	_outside.append(rain)
	for spot: Array in [[Vector3(0, 9, -11.5), Vector3(8, 9, 6)], [Vector3(-9, 9, -1), Vector3(5.5, 9, 7)], [Vector3(9, 9, -1), Vector3(5.5, 9, 7)]]:
		var sheet := WorldEffect.new()
		sheet.kind = "rain_column"
		sheet.position = spot[0]
		sheet.size = spot[1]
		sheet.amount = 5.0
		_track.add_child(sheet)
		_inside.append(sheet)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.022
	rope.bottom_radius = 0.022
	rope.height = 1.0
	rope.radial_segments = 6
	_cable.mesh = rope
	_cable.material_override = Build.paint("15171a", 0.6, 0.5)
	_cable.hide()
	add_child(_cable)
	_indoors(false)

func _bulb(under: Node3D, color: Color, size: float, power: float) -> StandardMaterial3D:
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color.BLACK
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = power
	glow.disable_fog = true
	var dot := MeshInstance3D.new()
	dot.mesh = ball
	dot.material_override = glow
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(dot)
	return glow

# ---- what happens ------------------------------------------------------

func _indoors(on_: bool) -> void:
	for node in _outside:
		node.visible = not on_
	for node in _inside:
		node.visible = on_
	_air.ambient_light_energy = 0.5 if on_ else 1.7

func _turn(yaw: float) -> void:
	_tully.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(_tully, "rotation_degrees:y", yaw, 0.7)

func _to_window() -> void:
	# On a box, or there would be nothing to see out of.
	_tully.position = Vector3(-0.3, 1.9, -2.38)
	_tully.rotation_degrees.y = 4.0
	_tully.settle_into(&"idle", 0.0)

func _alongside() -> void:
	_indoors(false)
	_rough = 2.1
	_cable.show()
	_tully.position = Vector3(-0.72, 1.93, -1.8)

## The cable goes, and the sea has her.
func _part() -> void:
	_loose = 0.0
	Sfx.play(&"pipe_burst", null, 0.0)

# ---- every frame -------------------------------------------------------

func _process(delta: float) -> void:
	_sail(delta)
	super(delta)

func _sail(delta: float) -> void:
	_swing = pow(clampf(inverse_lerp(on(&"land_15", -0.7), after(&"land_15", 0.15), _time), 0.0, 1.0), 1.6)
	for leg in _legs:
		if _time >= leg[0]:
			_track.position = (leg[1] as Vector3).lerp(leg[2], clampf(inverse_lerp(leg[0], leg[3], _time), 0.0, 1.0))
	_track.position += Vector3(-2.6, 0, -4.4) * _swing
	_track.rotation.y = deg_to_rad(34.0) * _swing
	var t := _time
	_boat.position.y = (sin(t * 0.9) * 0.16 + sin(t * 1.43 + 1.0) * 0.08) * _rough
	_boat.rotation = Vector3(sin(t * 0.83 + 0.6) * 0.035 + sin(t * 1.7) * 0.008, sin(t * 0.31) * 0.02, sin(t * 0.67) * 0.05 + sin(t * 1.31 + 2.0) * 0.015) * _rough
	_boat.rotation.z -= deg_to_rad(11.0) * _swing
	var sweep := (0.5 - 0.5 * cos(t * 3.6)) * deg_to_rad(66.0)
	for arm in _wipers:
		(arm[0] as Node3D).basis = (arm[1] as Basis) * Basis(Vector3.BACK, sweep)
	_wheel.basis = _wheel_was * Basis(Vector3.BACK, sin(t * 0.67 + 0.8) * 0.28 + sin(t * 1.9) * 0.05)
	_beam.global_basis = Basis(Vector3.UP, t * 0.62 + 2.2)
	if _beacon:
		var facing := maxf((-_beam.global_basis.z).dot((_camera.global_position - _beam.global_position).normalized()), 0.0)
		_beacon.emission_energy_multiplier = 3.0 + pow(facing, 60.0) * 90.0
	if _cable.visible:
		_string(delta)

func _string(delta: float) -> void:
	var from := to_local(_boat.to_global(BOW))
	var to := POST
	if _loose >= 0.0:
		_loose += delta
		# The free end goes back over the bow and into the water.
		var far := minf(_loose * 2.4, 1.0)
		to = POST.lerp(from + Vector3(4.0, -2.2, 5.0), far) + Vector3.UP * sin(far * PI) * 5.0
	var along := to - from
	_cable.position = (from + to) * 0.5
	_cable.basis = Basis(Quaternion(Vector3.UP, along.normalized())) * Basis.from_scale(Vector3(1, along.length(), 1))
