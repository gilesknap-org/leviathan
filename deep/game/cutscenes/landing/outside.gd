class_name LandingOutside extends Node3D
# The four looks at the Nellie from outside (A the long take, see outside_take.gd; STORYBOARD_2: B the crossing, C the picture to keep, D the
# berth): cameras with weight, and what she needs to be seen by from out there. Everything follows from the time given.
# Places are level with the course: +X starboard, +Y up from the long swell, -Z ahead; D stands on the jetty, in the scene.

const MARLOW: PackedScene = preload("res://models/setpieces/helmsman.glb")
const CABIN := 1.8
const HERE := "res://cutscenes/landing/"
## How long A lasts. Everything after it, picture, voice and sound, counts from its end: this is the one place to change it.
const HEAD := 23.0
## So long before that, in the black of the hood, the eye at the wheel takes over.
const HOOD := 0.45
## Screen seconds from the first picture.
const SHOTS := {&"a": Vector2(0.0, HEAD - HOOD), &"b": Vector2(HEAD + 23.5, HEAD + 27.0), &"c": Vector2(HEAD + 34.8, HEAD + 40.0), &"d": Vector2(HEAD + 49.5, HEAD + 53.0)}
## Upright angle of view, in degrees.
const LENS := {&"b": 36.0, &"c": 34.0, &"d": 36.0}
const FAR_OFF := 0.15
## The lens stays this far over the water below it.
const DRY := 0.95
## For what must light the boat and nothing else.
const HER := 1 << 15
## Keys as [seconds into the shot, value]; between them the motion never jerks.
const PLACE := {
	&"b": [[0.0, Vector3(5.8, 1.7, -6.8)], [1.1, Vector3(7.6, 1.9, -0.6)], [2.3, Vector3(10.4, 2.6, 8.4)], [3.5, Vector3(12.0, 3.5, 16.2)]],
	&"c": [[0.0, Vector3(25.0, 8.5, 50.0)], [1.5, Vector3(25.6, 11.0, 53.5)], [3.2, Vector3(27.0, 20.5, 67.0)], [5.2, Vector3(28.0, 28.0, 83.0)]],
	&"d": [[0.0, Vector3(-14.0, 3.95, 100.6)], [3.5, Vector3(-13.4, 3.95, 100.6)]],
}
const LOOK := {
	&"b": [[0.0, Vector3(1.2, 1.9, -5.6)], [1.1, Vector3(0.9, 2.2, -3.4)], [2.3, Vector3(0.7, 2.7, -1.2)], [3.5, Vector3(0.7, 3.0, -1.0)]],
	&"c": [[0.0, Vector3(-23.0, -7.0, -200.0)], [1.5, Vector3(-23.0, -7.4, -200.0)], [3.2, Vector3(-23.0, -5.5, -200.0)], [5.2, Vector3(-23.0, -2.5, -200.0)]],
	&"d": [[0.0, Vector3(-9.5, 2.9, 117.6)], [3.5, Vector3(-8.7, 2.75, 117.6)]],
}

var eye := Transform3D.IDENTITY
var fov := 40.0
## How near the lens can see; in the wheelhouse everything is close.
var near := FAR_OFF

var _helm: LandingHelm
var _sea: LandingSea
var _lamps: Array[Light3D] = []
var _halos: Array[MeshInstance3D] = []
var _bulbs: Array[Node3D] = []
var _moon := DirectionalLight3D.new()
var _coat: Node3D
var _hood: Array[Node3D] = []
var _hull: ShaderMaterial
var _pile: Node3D
var _planks: ShaderMaterial
var _jetty: MeshInstance3D
var _dry: Material
var _take := LandingTake.new()
var _door: Node3D
var _ajar := 0.0
var _shot := &""
var _stern: OmniLight3D

func build(helm: LandingHelm, sea: LandingSea) -> void:
	_helm = helm
	_sea = sea
	for m: VisualInstance3D in helm.boat.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= HER
	_make_lamps()
	_make_marlow()
	_make_pile()
	_door = helm.boat.find_child("door", true, false)
	_ajar = _door.rotation_degrees.y
	var hull := helm.boat.find_child("hull", true, false) as MeshInstance3D
	_hull = hull.material_override as ShaderMaterial
	dress(&"")

static func shot_at(time: float) -> StringName:
	for shot: StringName in SHOTS:
		if time >= SHOTS[shot].x and time < SHOTS[shot].y:
			return shot
	return &""

# ---- what she is seen by -------------------------------------------------

func _make_lamps() -> void:
	var boat := _helm.boat
	# The working lamps under the edge of the roof, on the after deck
	for side: String in ["lamp_deck_port", "lamp_deck_starboard"]:
		var at := (boat.find_child(side, true, false) as Node3D).position
		var spill := SpotLight3D.new()
		spill.light_color = Color("ffd9a2")
		spill.light_energy = 3.2
		spill.spot_range = 13.0
		spill.spot_angle = 66.0
		spill.spot_attenuation = 1.1
		spill.shadow_enabled = side == "lamp_deck_port"
		spill.light_volumetric_fog_energy = 0.0
		boat.add_child(spill)
		spill.position = at + Vector3(0, -0.05, 0.18)
		spill.rotation_degrees = Vector3(-38, 180, 0)
		_lamps.append(spill)
	# Her running lights, on what is near them
	for spec: Array in [["lamp_port", "ff2a1c", 0.8, 3.5], ["lamp_starboard", "2aff7a", 0.7, 3.5], ["lamp_stern", "fff2d8", 1.2, 5.0], ["lamp_mast", "fff2d8", 0.7, 5.0]]:
		var at := boat.find_child(spec[0], true, false) as Node3D
		var light := OmniLight3D.new()
		light.light_color = Color(spec[1] as String)
		light.light_energy = spec[2]
		light.omni_range = spec[3]
		light.light_volumetric_fog_energy = 0.0
		at.add_child(light)
		_lamps.append(light)
		if spec[0] == "lamp_stern":
			_stern = light
	# What the cabin lamp throws out through the panes, on rail, deck and spray
	var spill := OmniLight3D.new()
	spill.light_color = Color("ffb066")
	spill.light_energy = 1.1
	spill.omni_range = 7.0
	spill.light_volumetric_fog_energy = 0.0
	boat.add_child(spill)
	spill.position = Vector3(1.95, 3.0, -2.0)
	_lamps.append(spill)
	for spec: Array in [["lamp_mast", "ffe9c4", 0.040, 1.1, 1.0], ["lamp_mast_port", "ffe9c4", 0.026, 0.6, 0.6], ["lamp_mast_starboard", "ffe9c4", 0.026, 0.6, 0.6],
			["lamp_port", "ff2a18", 0.036, 0.9, 0.8], ["lamp_starboard", "28ff7c", 0.036, 0.9, 0.7], ["lamp_stern", "ffe9c4", 0.040, 1.0, 0.8],
			["lamp_deck_port", "ffcf90", 0.045, 1.1, 0.8], ["lamp_deck_starboard", "ffcf90", 0.045, 1.1, 0.8]]:
		var at := boat.find_child(spec[0], true, false) as Node3D
		# The bulbs that do for the seat are discs from out here
		for bulb in at.get_children():
			if bulb is MeshInstance3D:
				_bulbs.append(bulb)
		var m := StormAir.material(HERE + "outside_lamp.gdshader")
		m.set_shader_parameter(&"tint", Color(spec[1] as String))
		m.set_shader_parameter(&"core", spec[2])
		m.set_shader_parameter(&"wide", spec[3])
		m.set_shader_parameter(&"power", spec[4])
		var quad := MeshInstance3D.new()
		quad.mesh = QuadMesh.new()
		quad.material_override = m
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.extra_cull_margin = 20.0
		at.add_child(quad)
		_halos.append(quad)
	# Cloud light from behind her, which the camera can use and the sea does not need
	_moon.light_color = Color("9fc0e0")
	_moon.light_cull_mask = HER
	_moon.shadow_enabled = false
	_moon.light_volumetric_fog_energy = 0.0
	_moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_moon)

# ---- who is in there --------------------------------------------------

## Somebody tall in an oilskin with the hood up. The arms are those of play.
func _make_marlow() -> void:
	_coat = MARLOW.instantiate()
	_helm.boat.add_child(_coat)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("ffc45a")
	skin.roughness = 0.62
	skin.metallic_specular = 0.22
	skin.uv1_triplanar = true
	skin.uv1_scale = Vector3.ONE * 1.7
	skin.albedo_texture = load("res://world/textures/mat_fabric/albedo.jpg")
	skin.normal_enabled = true
	skin.normal_texture = load("res://world/textures/mat_fabric/normal.jpg")
	skin.normal_scale = 0.9
	var dark_ := StandardMaterial3D.new()
	dark_.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_.albedo_color = Color.BLACK
	for part: String in ["coat", "hood", "void"]:
		var m := _coat.find_child(part, true, false) as MeshInstance3D
		m.material_override = dark_ if part == "void" else skin
		if part != "coat":
			_hood.append(m)

func _seat() -> void:
	var gaze := _helm.eye.basis.get_euler()
	_coat.transform = Transform3D(Basis(Vector3.UP, gaze.y * 0.15), _helm.eye.origin)
	for m in _hood:
		m.basis = Basis.from_euler(Vector3(gaze.x * 0.55 - 0.05, gaze.y * 0.8, gaze.z))

## The planks of the set stand on piles that end below them. One goes on up, as they do in the level.
func _make_pile() -> void:
	_planks = StormAir.material(HERE + "outside_planks.gdshader")
	_planks.set_shader_parameter(&"wood", load("res://world/textures/wood/albedo.webp"))
	_planks.set_shader_parameter(&"wood_nrh", load("res://world/textures/wood/nrh.webp"))
	_planks.set_shader_parameter(&"noise", load(LandingStorm.NOISE))
	_jetty = get_parent().find_child("jetty", true, false) as MeshInstance3D
	_pile = Node3D.new()
	add_child(_pile)
	_pile.position = Vector3(-13.95, 0.0, 109.5)
	for spec: Array in [[0.25, 0.27, 5.6, 1.85, "wood"], [0.275, 0.275, 0.09, 4.3, "steel"], [0.275, 0.275, 0.09, 3.75, "steel"], [0.20, 0.25, 0.06, 4.68, "wood"]]:
		var post := CylinderMesh.new()
		post.top_radius = spec[0]
		post.bottom_radius = spec[1]
		post.height = spec[2]
		post.radial_segments = 20
		var m := MeshInstance3D.new()
		m.mesh = post
		m.material_override = _planks if spec[4] == "wood" else WorldMaterials.find(spec[4])
		m.position.y = spec[3]
		m.layers |= HER
		_pile.add_child(m)
	# The next lamp up the jetty, on what stands near the lens
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffb45c")
	lamp.light_energy = 0.3
	lamp.omni_range = 11.0
	lamp.light_volumetric_fog_energy = 0.0
	_pile.add_child(lamp)
	lamp.position = Vector3(-2.6, 7.2, -5.2)

const MOON := {&"a": [Vector3(-1.0, -0.75, 0.35), 0.5], &"b": [Vector3(-0.8, -0.5, 0.6), 0.45], &"c": [Vector3(0.3, -0.8, 1.0), 0.35], &"d": [Vector3(-0.5, -0.6, -1.0), 0.3]}

## Called with the shot's letter, or nothing for the seat.
func dress(shot: StringName) -> void:
	# Hooked back against the wall, for the lens to come in by
	if shot == &"a":
		_door.rotation_degrees.y = -158.0
	elif _shot == &"a":
		_door.rotation_degrees.y = _ajar
	_shot = shot
	var on := shot != &""
	for l: Node3D in _lamps:
		l.visible = on
	for l: Node3D in _halos:
		l.visible = on
	for bulb in _bulbs:
		bulb.visible = not on
	_moon.visible = on
	_coat.visible = on
	_pile.visible = shot == &"d"
	if _jetty:
		if shot == &"d":
			_dry = _jetty.material_override
			_jetty.material_override = _planks
		elif _dry:
			_jetty.material_override = _dry
			_dry = null
	if _hull:
		_hull.set_shader_parameter(&"seen", 1.0 if on else 0.0)
	if on:
		_moon.light_energy = MOON[shot][1]
		_moon.basis = Basis.looking_at((MOON[shot][0] as Vector3).normalized())

# ---- the cameras ----------------------------------------------------------

## `time` in screen seconds, `t` on the sea's clock, `course` where the boat goes, level, in the scene.
func at(time: float, t: float, course: Transform3D) -> void:
	var shot := shot_at(time)
	if shot != _shot:
		dress(shot)
	if shot == &"":
		return
	_helm.hands.show()
	_seat()
	# Seen from the dark a lit room looks brighter than it is to those who sit in it
	var since: float = time - SHOTS[shot].x
	for l: Array in _helm._lamps:
		(l[0] as Light3D).light_energy *= lerpf(CABIN, 1.0, smoothstep(HEAD - 3.0, HEAD - 0.8, since)) if shot == &"a" else CABIN
	near = FAR_OFF
	_graze(smoothstep(17.0, 17.8, since) * (1.0 - smoothstep(20.0, 20.6, since)) if shot == &"a" else 0.0)
	if shot == &"a":
		_long_take(since, t, course)
		return
	fov = LENS[shot]
	var place := along(PLACE[shot], since)
	var look := along(LOOK[shot], since)
	var here := course * place
	var there := course * look
	match shot:
		&"d":
			here = place
			there = look
		&"c":
			# High enough to keep out of the sea's business
			here.y = place.y
			there.y = look.y
		_:
			here.y = _over(here, place, t, course)
			there.y = _long(course.origin.x, course.origin.z, t, 0.9) + look.y
	eye = Transform3D(Basis.IDENTITY, here).looking_at(there)
	_sway(time, 1.0)

## Her stern is a black slab to who comes down on it: for that moment the lamps she has lie along its wet edge and on the roller there.
func _graze(much: float) -> void:
	_stern.position.z = 0.42 * much
	if _hull:
		_hull.set_shader_parameter(&"graze", much)

## Somebody holds it, or the wind does.
func _sway(time: float, much: float) -> void:
	if not Settings.on(&"reduce_motion"):
		eye.basis = eye.basis * Basis.from_euler(Vector3(sin(time * 0.93) * 0.0022 + sin(time * 2.1) * 0.0008, sin(time * 0.71 + 1.0) * 0.0026, sin(time * 0.57) * 0.004) * much)

## The height that goes with a place: over the long swell, hers when it is near her, and never where the water comes to the lens.
func _over(here: Vector3, place: Vector3, t: float, course: Transform3D) -> float:
	var hers := _long(course.origin.x, course.origin.z, t, 0.9)
	var close := smoothstep(16.0, 4.0, Vector2(place.x, place.z).length())
	var y := lerpf(_long(here.x, here.z, t, 1.1), hers, close) + place.y
	var water := _crest(here.x, here.z, t) + DRY
	# Lifts before the water comes to it, and softly
	return water + _soft(y - water)

## The sea's at first, then hers, and Marlow's at the end. The last moment is the eye at the wheel.
func _long_take(s: float, t: float, course: Transform3D) -> void:
	var key := _take.at(s)
	var place: Vector3 = key[0]
	var ride := course * _helm.boat.transform
	var hers := smoothstep(LandingTake.HERS.x, LandingTake.HERS.y, s)
	var marlows := smoothstep(LandingTake.MARLOWS.x, LandingTake.MARLOWS.y, s)
	var here := course * place
	if hers < 1.0:
		here.y = lerpf(_over(here, place, t, course), place.y, smoothstep(6.0, 25.0, place.y))
	# Far astern her pitching would swing it by metres: there it takes only her heave, and the rest as it comes over the deck
	var deck := Transform3D(course.basis.slerp(ride.basis.orthonormalized(), smoothstep(34.0, 7.0, place.length())), ride.origin)
	here = here.lerp(deck * (place + (_helm.eye.origin - LandingHelm.EYE) * marlows), hers)
	var there: Vector3 = course * (key[1] as Vector3)
	there.y += _long(course.origin.x, course.origin.z, t, 0.9)
	var look := (there.lerp(deck * (key[1] as Vector3), hers) - here).normalized()
	look = look.slerp((course.basis * LandingTake.ISLAND).normalized(), key[2])
	eye = Transform3D(Basis.looking_at(look, Vector3.UP.lerp(ride.basis.y, hers)), here)
	if not Settings.on(&"reduce_motion"):
		eye.basis = eye.basis * Basis(Vector3.BACK, -_take.bank(s, course.basis.inverse() * eye.basis.x))
	_sway(s, lerpf(1.6, 0.0, smoothstep(HEAD - 5.0, HEAD - 2.0, s)))
	eye.basis = eye.basis.orthonormalized().slerp((ride.basis * _helm.eye.basis).orthonormalized(), marlows)
	fov = lerpf(key[3], _helm.fov, marlows)
	near = lerpf(FAR_OFF, 0.05, smoothstep(HEAD - 4.0, HEAD - 3.0, s))

static func _soft(over: float) -> float:
	return 0.5 * (over + sqrt(over * over + 0.16))

## The highest water within an arm's length of the lens, now and in a moment.
func _crest(x: float, z: float, t: float) -> float:
	var sum := 0.0
	for by: Vector3 in [Vector3.ZERO, Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2), Vector3(0, 0.25, 0), Vector3(0, -0.25, 0)]:
		sum += exp(6.0 * _sea.height(x + by.x, z + by.z, t + by.y))
	return log(sum / 3.0) / 6.0

## The water's height there without its quick parts: what a heavy boat with a camera on it would do.
func _long(x: float, z: float, t: float, span: float) -> float:
	var sum := 0.0
	var all := 0.0
	for i in range(-4, 5):
		var w := 1.0 - absf(i) / 5.0
		sum += w * _sea.height(x, z, t + span * i / 4.0)
		all += w
	return sum / all

## Through the keys with no corner in place or speed; rests at neither end, so that a cut never finds it standing still.
static func along(keys: Array, s: float) -> Vector3:
	var n := keys.size()
	s = clampf(s, keys[0][0], keys[n - 1][0])
	var i := 0
	while i < n - 2 and s > keys[i + 1][0]:
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var span: float = b[0] - a[0]
	var u := (s - float(a[0])) / span
	return (a[1] as Vector3).cubic_interpolate_in_time(b[1], _beyond(keys, i - 1), _beyond(keys, i + 2), u, span, _when(keys, i - 1) - a[0], _when(keys, i + 2) - a[0])

static func _beyond(keys: Array, i: int) -> Vector3:
	var n := keys.size()
	if i < 0:
		return (keys[0][1] as Vector3) * 2.0 - keys[1][1]
	if i >= n:
		return (keys[n - 1][1] as Vector3) * 2.0 - keys[n - 2][1]
	return keys[i][1]

static func _when(keys: Array, i: int) -> float:
	var n := keys.size()
	if i < 0:
		return keys[0][0] * 2.0 - keys[1][0]
	if i >= n:
		return keys[n - 1][0] * 2.0 - keys[n - 2][0]
	return keys[i][0]
