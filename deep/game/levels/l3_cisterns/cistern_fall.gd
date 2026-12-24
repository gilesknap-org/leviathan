class_name CisternFall extends Node3D
# The slow waterfall of light: hundreds of threads down the middle of the bell, and lamps that sink with the light.

@export var height := 47.0
@export var radius := 2.6
@export var strands := 230
@export var lamps := 4
## Seconds for a lamp to go from top to bottom.
@export var descent := 24.0
@export var energy := 5.0
@export var reach := 26.0

var _lamps: Array[OmniLight3D] = []

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var list := []
	for i in strands:
		var a := rng.randf() * TAU
		# Three loose curtains rather than an even column
		var fold := 0.65 + 0.35 * sin(a * 3.0 + 0.7)
		var r := radius * sqrt(rng.randf()) * lerpf(0.55, 1.35, fold)
		var top := rng.randf_range(-3.0, 0.0) if rng.randf() < 0.75 else rng.randf_range(-height * 0.5, 0.0)
		var length := (height + top) * (rng.randf_range(0.93, 0.99) if rng.randf() < 0.6 else rng.randf_range(0.35, 0.95))
		list.append([Vector3(cos(a) * r, top, sin(a) * r), length, 26])
	var node := MeshInstance3D.new()
	node.mesh = CisternThreads.mesh(list, 21)
	node.material_override = CisternThreads.material(0.75, {width = 0.012, sway = 0.7, speed = 0.05, beads = 4.0, near_fade = 1.5})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.extra_cull_margin = 4.0
	add_child(node)
	for i in lamps:
		var o := OmniLight3D.new()
		o.light_color = Color("3fb8ff").lerp(Color("35ffc0"), 0.25 + 0.2 * (i % 2))
		o.omni_range = reach
		o.omni_attenuation = 1.1
		o.light_specular = 0.6
		o.light_volumetric_fog_energy = 1.6
		add_child(o)
		_lamps.append(o)
	_place()

func _process(_delta: float) -> void:
	_place()

func _place() -> void:
	var time := WorldFx.current.time if WorldFx.current else 0.0
	for i in _lamps.size():
		var t := fposmod(time / descent + float(i) / _lamps.size(), 1.0)
		_lamps[i].position.y = -height * t * 0.98 - 0.4
		_lamps[i].light_energy = energy * smoothstep(0.0, 0.14, t) * smoothstep(1.0, 0.86, t) * (1.0 + 0.35 * WorldFx.pulse)
