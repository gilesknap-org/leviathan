class_name CisternLantern extends Node3D
# One of Vance's lamps: a small brass hurricane lamp that has no business still burning. The only warm light down here.

@export var energy := 2.6
@export var reach := 9.0
@export var shadow := true
## Hangs from a cord this long instead of standing.
@export var cord := 0.0
@export var lit := true

var _light: OmniLight3D
var _seed := 0.0
var _home := Vector3.ZERO

func _ready() -> void:
	_seed = position.x * 3.1 + position.z * 1.7
	var brass := Build.paint("9a7436", 0.85, 0.38)
	Build.part(self, Build.tube(0.075, 0.085, 0.06, 18), brass, Vector3(0, 0.03, 0))
	Build.part(self, Build.tube(0.03, 0.062, 0.05, 18), brass, Vector3(0, 0.085, 0))
	Build.part(self, Build.tube(0.028, 0.055, 0.05, 18), brass, Vector3(0, 0.275, 0))
	for a: float in [0.0, PI * 0.5, PI, PI * 1.5]:
		Build.part(self, Build.tube(0.004, 0.004, 0.17, 6), brass, Vector3(cos(a) * 0.052, 0.18, sin(a) * 0.052))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.66, 0.30) if lit else Color(0.2, 0.2, 0.18)
	glass.emission_enabled = lit
	glass.emission = Color(1.0, 0.52, 0.16)
	glass.emission_energy_multiplier = 3.2
	glass.roughness = 0.2
	Build.part(self, Build.ball(Vector3(0.085, 0.15, 0.085), 16), glass, Vector3(0, 0.18, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.041
	Build.part(self, ring, brass, Vector3(0, 0.335, 0), Vector3(90, 0, 0))
	if cord > 0.0:
		Build.part(self, Build.tube(0.006, 0.006, cord, 6), Build.paint("4a4030", 0.0, 0.9), Vector3(0, 0.37 + cord * 0.5, 0)).name = "Cable"
		_home = position
	if not lit:
		return
	_light = OmniLight3D.new()
	_light.light_color = Color("ff9a48")
	_light.omni_range = reach
	_light.omni_attenuation = 1.15
	_light.shadow_enabled = shadow
	_light.shadow_bias = 0.05
	_light.shadow_normal_bias = 1.2
	_light.light_size = 0.04
	_light.light_volumetric_fog_energy = 0.7
	_light.position.y = 0.24
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	_light.distance_fade_shadow = 24.0
	add_child(_light)

func _process(_delta: float) -> void:
	if not _light:
		return
	var t := Time.get_ticks_msec() * 0.001 + _seed
	_light.light_energy = energy * (1.0 + 0.05 * sin(t * 7.3) + 0.04 * sin(t * 12.7 + 1.0) - 0.22 * WorldFx.pulse)
	if cord > 0.0:
		# It swings from where its cord is tied.
		rotation = Vector3(sin(t * 1.1) * 0.03, 0, cos(t * 0.9) * 0.03) * (1.0 + WorldFx.pulse * 1.5) / maxf(cord * 0.6, 1.0)
		position = _home + Vector3.UP * (cord + 0.37) - basis.y * (cord + 0.37)
