class_name HeightsSky extends Node3D
# The weather of the Heights: the sun on its rail, the light it gives, and what colour the air is.
# Four settings: noon, afternoon (after one token), a sunset that sticks (two), and parade night (three).

const NOON := 0
const LATER := 1
const SUNSET := 2
const PARADE := 3
const RAIL := {rx = 64.0, h = 33.0, cz = 6.0, p = 2.6}
const TIMES: Array[Dictionary] = [
	{u = 0.36, dusk = 0.0, night = 0.0, sun = "fff0cf", energy = 1.3, ambient = "d6e8ff", ambient_energy = 0.5, fog = "bfe4ff", density = 0.0012, exposure = 1.0, bulbs = 1.6, sky = 1.0, saturation = 1.14},
	{u = 0.62, dusk = 0.12, night = 0.0, sun = "ffe2a4", energy = 1.3, ambient = "dcdcf0", ambient_energy = 0.46, fog = "ffe2c0", density = 0.0014, exposure = 1.0, bulbs = 2.0, sky = 1.0, saturation = 1.14},
	{u = 0.915, dusk = 1.0, night = 0.0, sun = "ff9a52", energy = 1.45, ambient = "c79fd8", ambient_energy = 0.42, fog = "ff9f78", density = 0.0024, exposure = 1.04, bulbs = 4.0, sky = 1.0, saturation = 1.18},
	{u = 0.955, dusk = 1.0, night = 0.62, sun = "ff6f5a", energy = 0.7, ambient = "8478e0", ambient_energy = 0.42, fog = "8a5fc0", density = 0.0032, exposure = 1.08, bulbs = 6.5, sky = 0.8, saturation = 1.2},
]
## Places with a light of their own: the sun's share, ambient, fog.
@export var rooms: Array[Dictionary] = []

var stage := NOON
var now := {}
var light := DirectionalLight3D.new()
## Daylight off the painted sky opposite the sun, and off the warm paving. Neither throws a shadow.
var skylight := DirectionalLight3D.new()
var bounce := DirectionalLight3D.new()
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
	light.light_volumetric_fog_energy = 0.4
	add_child(light)
	for soft: DirectionalLight3D in [skylight, bounce]:
		soft.light_specular = 0.0
		soft.light_volumetric_fog_energy = 0.0
		add_child(soft)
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
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 6.0
	_env.adjustment_color_correction = null
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.02
	_env.glow_hdr_threshold = 1.35
	_env.volumetric_fog_ambient_inject = 0.0
	_env.volumetric_fog_gi_inject = 0.0
	_env.ssao_intensity = 1.6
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
	skylight.look_at_from_position(Vector3(-from.x, 26.0, 30.0 - from.z), target, Vector3.UP)
	bounce.look_at_from_position(Vector3(from.x * 0.3, -20.0, 12.0), target, Vector3.UP)
	var k := dark if _room else 0.0
	var share: float = _room.get("sun", 1.0) if _room else 1.0
	light.light_color = Color(now.sun)
	light.light_energy = now.energy * lerpf(1.0, share, k)
	skylight.light_color = Color(now.ambient)
	skylight.light_energy = now.energy * 0.22 * lerpf(1.0, share, k)
	bounce.light_color = Color(now.sun)
	bounce.light_energy = now.energy * 0.16 * lerpf(1.0, share, k)
	# The game's global illumination takes the place of ambient light and cannot see a painted sky: every shadow went black
	_env.sdfgi_enabled = false
	_env.ambient_light_color = Color(now.ambient).lerp(Color(_room.get("ambient", "ffffff")), k)
	_env.ambient_light_energy = lerpf(now.ambient_energy, _room.get("energy", now.ambient_energy), k)
	_env.ambient_light_sky_contribution = 0.0
	_env.fog_light_color = Color(now.fog).lerp(Color(_room.get("fog", "000000")), k)
	_env.fog_density = lerpf(now.density, _room.get("density", now.density), k)
	_env.volumetric_fog_density = lerpf(0.0006, _room.get("mist", 0.0006), k)
	_env.volumetric_fog_albedo = _env.fog_light_color
	_env.tonemap_exposure = lerpf(now.exposure, _room.get("exposure", 1.0), k)
	_env.adjustment_contrast = 1.03
	_env.adjustment_saturation = now.saturation
	if WorldFx.current:
		WorldFx.current._live.volume = 0.0006
		WorldFx.current._live.volume_color = _env.fog_light_color.to_html(false)
	HeightsParts.material("bulb").set_shader_parameter(&"energy", now.bulbs)
	if _sky:
		_sky.set_shader_parameter(&"dusk", now.dusk)
		_sky.set_shader_parameter(&"night", now.night)
		_sky.set_shader_parameter(&"sun_at", at)
		_sky.set_shader_parameter(&"bright", now.sky)
