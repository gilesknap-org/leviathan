class_name HeightsSky extends Node3D
# The weather of the Heights: the sun on its rail, the light it gives, and what colour the air is.
# Four settings: noon, afternoon (after one token), a sunset that sticks (two), and parade night (three).

const NOON := 0
const LATER := 1
const SUNSET := 2
const PARADE := 3
const RAIL := {rx = 64.0, h = 33.0, cz = 6.0, p = 2.6}
## up, side, ground: the light in the shadows, from the painted sky overhead, the haze along the walls and the paving.
const TIMES: Array[Dictionary] = [
	{u = 0.36, dusk = 0.0, night = 0.0, sun = "fff0d6", energy = 1.75, up = "a9c6d8", side = "dfe0d2", ground = "a8906c", ambient = "d9e0dc", ambient_energy = 0.62, fog = "cfdcd8", density = 0.0012, mist = 0.0014, exposure = 1.14, bulbs = 0.9, sky = 1.0, saturation = 1.08},
	{u = 0.62, dusk = 0.14, night = 0.0, sun = "ffdba2", energy = 1.8, up = "a8b8c8", side = "ecd8b4", ground = "ac8a5e", ambient = "e2d6c0", ambient_energy = 0.55, fog = "ead2b0", density = 0.0019, mist = 0.0030, exposure = 1.18, bulbs = 1.4, sky = 1.0, saturation = 1.06},
	{u = 0.915, dusk = 1.0, night = 0.0, sun = "ff9a55", energy = 1.75, up = "7d7aa6", side = "dc957a", ground = "8c5a48", ambient = "b88c9a", ambient_energy = 0.48, fog = "e08c66", density = 0.0018, mist = 0.0028, exposure = 1.16, bulbs = 3.0, sky = 1.0, saturation = 1.12},
	{u = 0.955, dusk = 1.0, night = 0.75, sun = "d8606c", energy = 0.45, up = "3f4684", side = "6a5288", ground = "4c3650", ambient = "6c64a8", ambient_energy = 0.6, fog = "4a3c70", density = 0.0028, mist = 0.0050, exposure = 1.5, bulbs = 5.0, sky = 1.0, saturation = 1.12},
]
## Places with a light of their own: the sun's share, ambient, fog.
@export var rooms: Array[Dictionary] = []

var stage := NOON
var now := {}
var light := DirectionalLight3D.new()
## What the shadows are lit by: only ever seen by the ambient light and in the enamel.
var skylight := ProceduralSkyMaterial.new()
var sun: Node3D
var face: Node3D
var dark := 0.0
var _env: Environment
var _sky: ShaderMaterial
var _room := {}
var _from := {}
var _mix := 1.0
var _jerk := 0.0
var _squeal := 0.0
var _shown := []

static func rail(u: float) -> Vector3:
	var a := deg_to_rad(10.0 + 157.0 * u)
	var k: float = 0.94 * pow(pow(absf(cos(a)), RAIL.p) + pow(absf(sin(a)), RAIL.p), -1.0 / RAIL.p)
	return Vector3(cos(a) * k * RAIL.rx, sin(a) * k * RAIL.h, RAIL.cz)

func _ready() -> void:
	add_to_group(&"heights_sky")
	now = TIMES[stage].duplicate()
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance = 110.0
	light.directional_shadow_split_1 = 0.07
	light.directional_shadow_split_2 = 0.2
	light.directional_shadow_split_3 = 0.45
	light.directional_shadow_blend_splits = true
	light.light_angular_distance = 0.8
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.4
	light.light_volumetric_fog_energy = 0.55
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(light)
	sun = HeightsParts.part(self, "sun")
	face = HeightsParts.part(self, "sun_face")
	add_child(sun)
	sun.add_child(face)
	for m: MeshInstance3D in sun.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var geo := HeightsParts.geo(self)
	for n: String in ["air__sky", "air__sun_rail"]:
		var dome := geo.get_node_or_null(n) as MeshInstance3D if geo else null
		if dome:
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			dome.extra_cull_margin = 50.0
			if n == "air__sky":
				_sky = dome.mesh.surface_get_material(0) as ShaderMaterial
	_claim.call_deferred()

## The pipeline's presets are all for caves; this level paints over the station one.
func _claim() -> void:
	var level := get_parent()
	while level and not level.has_node("Environment"):
		level = level.get_parent()
	if not level:
		return
	_env = (level.get_node("Environment") as WorldEnvironment).environment
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.adjustment_color_correction = null
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.5
	_env.volumetric_fog_ambient_inject = 0.05
	_env.volumetric_fog_gi_inject = 0.0
	# Nothing here has a global illumination to darken its corners: this does it alone, and takes a little of the sun too
	_env.ssao_radius = 1.5
	_env.ssao_intensity = 3.4
	_env.ssao_power = 1.35
	_env.ssao_light_affect = 0.3
	var over := Sky.new()
	skylight.sun_angle_max = 0.0
	skylight.sky_curve = 0.25
	skylight.ground_curve = 0.12
	over.sky_material = skylight
	over.radiance_size = Sky.RADIANCE_SIZE_64
	over.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_env.sky = over
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_apply()

func to(next: int, seconds := 7.0) -> void:
	if next == stage:
		return
	_from = now.duplicate()
	stage = next
	_mix = 0.0 if seconds > 0.0 else 1.0
	_jerk = seconds
	if seconds <= 0.0:
		now = TIMES[stage].duplicate()
	else:
		HeightsParts.play(self, "sun_squeal", rail(now.u), 4.0, 1.0, 160.0)

func _process(delta: float) -> void:
	if _mix < 1.0:
		_mix = minf(_mix + delta / _jerk, 1.0)
		# It goes in jerks: eight pulls of the chain
		var k := _mix * 8.0
		var pulled := (floorf(k) + smoothstep(0.0, 0.45, fposmod(k, 1.0))) / 8.0
		for key: String in TIMES[stage]:
			var a: Variant = _from[key]
			var b: Variant = TIMES[stage][key]
			now[key] = lerpf(a, b, minf(pulled if key == "u" else _mix, 1.0)) if b is float else Color(a).lerp(Color(b), _mix).to_html(false)
	elif stage == SUNSET:
		# Stuck. It keeps trying.
		_squeal -= delta
		if _squeal <= 0.0:
			_squeal = randf_range(9.0, 21.0)
			_twitch()
	_find_room(delta)
	_apply()

func _twitch() -> void:
	HeightsParts.play(self, "sun_squeal", rail(now.u), -3.0, 1.35, 140.0)
	var t := create_tween()
	var at: float = TIMES[SUNSET].u
	for i in 3:
		t.tween_method(func(u: float) -> void: now.u = u, at, at + 0.008, 0.09)
		t.tween_method(func(u: float) -> void: now.u = u, at + 0.008, at, 0.22)

func _find_room(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var want := {}
	for r in rooms:
		var lo := Vector3(r.lo[0], r.lo[1], r.lo[2])
		var hi := Vector3(r.hi[0], r.hi[1], r.hi[2])
		if AABB(lo, hi - lo).has_point(cam.global_position):
			want = r
	if want and want != _room:
		_room = want
		if dark < 0.05:
			dark = 0.0
	dark = move_toward(dark, 1.0 if want else 0.0, delta * 1.4)

func _apply() -> void:
	if not _env:
		return
	var at := rail(now.u)
	sun.position = at
	var target := Vector3(0, 1.0, 0)
	sun.look_at(target, Vector3.UP, true)
	# Low suns would light the prom edge-on: lift the light, not the picture
	var from := Vector3(at.x, maxf(at.y, 13.0), at.z + 10.0)
	light.look_at_from_position(from, target, Vector3.UP)
	var k := dark if _room else 0.0
	var share: float = _room.get("sun", 1.0) if _room else 1.0
	light.light_color = Color(now.sun)
	light.light_energy = now.energy * lerpf(1.0, share, k)
	if _shown != [now.up, now.side, now.ground]:
		_shown = [now.up, now.side, now.ground]
		skylight.sky_top_color = Color(now.up)
		skylight.sky_horizon_color = Color(now.side)
		skylight.ground_horizon_color = Color(now.side).lerp(Color(now.ground), 0.5)
		skylight.ground_bottom_color = Color(now.ground)
	# The game's global illumination takes the place of ambient light and cannot see a painted sky: every shadow went black
	_env.sdfgi_enabled = false
	_env.ambient_light_color = Color(now.ambient).lerp(Color(_room.get("ambient", "ffffff")), k)
	_env.ambient_light_energy = lerpf(now.ambient_energy, _room.get("energy", now.ambient_energy), k)
	_env.ambient_light_sky_contribution = 1.0 - k
	_env.background_energy_multiplier = lerpf(1.0, 0.25, k)
	_env.fog_light_color = Color(now.fog).lerp(Color(_room.get("fog", "000000")), k)
	_env.fog_density = lerpf(now.density, _room.get("density", now.density), k)
	_env.volumetric_fog_density = lerpf(now.mist, _room.get("mist", now.mist), k)
	_env.volumetric_fog_albedo = _env.fog_light_color
	_env.tonemap_exposure = lerpf(now.exposure, _room.get("exposure", 1.0) * 1.12, k)
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = now.saturation
	if WorldFx.current:
		WorldFx.current._live.volume = now.mist * 0.5
		WorldFx.current._live.volume_color = _env.fog_light_color.to_html(false)
	HeightsParts.material("bulb").set_shader_parameter(&"energy", now.bulbs)
	if _sky:
		_sky.set_shader_parameter(&"dusk", now.dusk)
		_sky.set_shader_parameter(&"night", now.night)
		_sky.set_shader_parameter(&"sun_at", at)
		_sky.set_shader_parameter(&"bright", now.sky)
