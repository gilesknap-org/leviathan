class_name LightFixture extends Node3D
# A lamp or an unseen light by kind. Tables below; `group` ties it to a power circuit (WorldFx.set_power).

# mesh: kit piece. at, aim: light position and direction (aim only counts for a lamp with an angle, its own or the layout's). style: steady, flicker (a weak supply: slow brown-outs; a `fill` is a fire and wavers), dying (its own slow swells), alarm, breathe, sway
const KINDS := {
	"caged": {mesh = "lamp_caged", at = Vector3(0, -0.24, 0), color = "ffc78c", energy = 3.2, range = 11.0, shadow = true, hang = true, aim = Vector3(0, -1, 0)},
	"tube": {mesh = "lamp_tube", at = Vector3(0, -0.22, 0), color = "cfeae0", energy = 2.0, range = 9.5, shadow = false},
	"strip": {mesh = "ceil_light_tube", at = Vector3(0, -0.6, 0), color = "ffe2bc", energy = 3.4, range = 11.0, shadow = true},
	"corridor": {mesh = "corridor_tube", at = Vector3(0, 2.75, -1), color = "ffe2bc", energy = 2.4, range = 7.5, shadow = false},
	"emergency": {mesh = "lamp_emergency", at = Vector3(0, 0, -0.3), color = "ff2a18", energy = 2.2, range = 8.0, shadow = false, style = "alarm"},
	"flood": {mesh = "lamp_flood", at = Vector3(0, 1.85, -0.12), color = "ffe0b0", energy = 9.0, range = 28.0, angle = 40.0, shadow = true, fog = 1.6, aim = Vector3(0, -0.12, -1)},
	"desk": {mesh = "lamp_desk", at = Vector3(0, 0.36, -0.16), color = "ffc27a", energy = 1.8, range = 5.0, shadow = false},
	"mast": {at = Vector3(0, 9.0, -0.4), color = "dfeaff", energy = 16.0, range = 38.0, angle = 48.0, shadow = true, fog = 1.4, aim = Vector3(0, -0.8, -1)},
	"amber": {color = "ff6a18", energy = 3.2, range = 7.0, shadow = false, style = "breathe", soft = true},
	"bio": {color = "38d0b0", energy = 2.2, range = 6.0, shadow = false, style = "breathe", soft = true},
	"blood": {color = "ff2c14", energy = 1.2, range = 7.0, shadow = false, style = "breathe", soft = true},
	"shaft": {color = "9fc4e6", energy = 34.0, range = 22.0, angle = 24.0, shadow = true, fog = 2.6, edge = 0.45, aim = Vector3(0, -1, 0)},
	"spot": {color = "ffd9a8", energy = 6.0, range = 14.0, angle = 34.0, shadow = true, fog = 1.0, aim = Vector3(0, -1, 0)},
	"fill": {color = "5a7a90", energy = 0.5, range = 9.0, shadow = false, soft = true},
	"screen": {color = "50ffb0", energy = 0.5, range = 3.0, shadow = false},
}

const SAG_EVERY := 30.0

@export var kind := "caged"
@export var group := ""
@export var color := Color(0, 0, 0, 0)
@export var energy := 0.0
@export var reach := 0.0
@export var angle := 0.0
@export var fog := -1.0
## How much of it shines back from polished things, 0 to 1. Below 0 follows the kind.
@export var shine := -1.0
@export var style := ""
## "auto" follows the kind, else "on" or "off".
@export var shadow := "auto"
## Powered at the start. Lamps on a circuit usually start dark.
@export var powered := true
## Bigger means this lamp wins a shadow slot over nearer ones.
@export var priority := 1.0

var light: Light3D
var wants_shadow := false
var base_energy := 1.0
var tone := Color.WHITE
var level := 0.0
var _target := 0.0
var _mesh: MeshInstance3D
var _seed := 0.0
var _style := ""
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO
var _hang := false

func _ready() -> void:
	var k: Dictionary = KINDS[kind]
	_seed = fposmod(global_position.x * 3.7 + global_position.z * 7.3 + global_position.y, 100.0)
	_style = style if style else k.get("style", "steady")
	_hang = k.get("hang", false)
	tone = color if color.a > 0.0 else Color(k.color)
	if k.has("mesh"):
		_mesh = MeshInstance3D.new()
		_mesh.mesh = load("res://world/kit/%s.res" % k.mesh)
		_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh.visibility_range_end = 60.0
		_mesh.set_instance_shader_parameter(&"lamp", Vector3(tone.r, tone.g, tone.b))
		add_child(_mesh)
	var cone := angle if angle > 0.0 else float(k.get("angle", 0.0))
	if cone > 0.0:
		var s := SpotLight3D.new()
		s.spot_angle = cone
		s.spot_angle_attenuation = k.get("edge", 0.9)
		s.spot_range = reach if reach > 0.0 else k.range
		s.spot_attenuation = 1.1
		light = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = reach if reach > 0.0 else k.range
		# A light with no lamp to be seen must not give itself away with a hot spot on the nearest wall
		o.omni_attenuation = 0.8 if kind == "fill" else 1.35
		light = o
	light.position = k.get("at", Vector3.ZERO)
	var aim: Vector3 = k.get("aim", Vector3.FORWARD)
	if cone > 0.0:
		light.basis = Basis.looking_at(aim, Vector3.UP if absf(aim.normalized().y) < 0.95 else Vector3.FORWARD)
	light.light_color = tone
	light.light_specular = shine if shine >= 0.0 else (0.25 if k.get("soft", false) else 0.8)
	light.light_volumetric_fog_energy = fog if fog >= 0.0 else k.get("fog", 0.6)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 48.0 if cone <= 0.0 else 90.0
	light.distance_fade_length = 14.0
	light.shadow_bias = 0.06
	light.shadow_normal_bias = 1.4
	light.shadow_blur = 1.3
	base_energy = (energy if energy > 0.0 else float(k.energy)) * (0.65 if kind == "fill" else 1.0)
	wants_shadow = shadow == "on" or (shadow == "auto" and k.shadow)
	add_child(light)
	add_to_group(&"light_fixtures")
	if group:
		add_to_group("circuit_" + group)
	level = 1.0 if powered else 0.0
	_target = level
	_show(level)

## Switches the lamp; tubes stutter on.
func power(on: bool, delay := 0.0) -> void:
	powered = on
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
		if powered != on or not is_inside_tree():
			return
	_target = 1.0 if on else 0.0

## A nudge from the pulse, a blast or a passing monster.
func sway(force: Vector2) -> void:
	if _hang and _mesh:
		RestPaint.hold(_mesh)
	_swing_speed += force

func _process(delta: float) -> void:
	level = move_toward(level, _target, delta * (3.0 if _target > level else 9.0))
	var t := Time.get_ticks_msec() * 0.001 + _seed
	var amount := level
	if level > 0.0 and level < 1.0 and kind == "tube":
		amount *= step(0.45, fposmod(sin(floor(t * 17.0)) * 43.7, 1.0))
	match _style:
		"flicker":
			if kind == "fill":
				amount *= 1.0 - 0.16 * _noise(t * 4.0) - 0.08 * _noise(t * 9.0)
			else:
				# The lamps sag nearly together, for they hang on one supply: the clock is shared but for half a second
				amount *= 1.0 - _sag(t - _seed * 0.995)
				_redden(amount)
		"dying":
			amount *= 0.12 + 0.88 * smoothstep(0.25, 0.75, _noise(t * 0.28))
			_redden(amount)
		"alarm":
			amount *= 0.62 + 0.38 * sin(t * 1.9)
		"breathe":
			amount *= 0.86 + 0.10 * sin(t * 0.8) + 0.22 * WorldFx.pulse
	_show(amount)
	if _hang and _mesh:
		_swing_speed += (-_swing * 9.0 - _swing_speed * 0.9) * delta
		_swing += _swing_speed * delta
		if _swing.length_squared() > 0.000001:
			var tilt := Basis.from_euler(Vector3(_swing.y, 0, _swing.x))
			_mesh.basis = tilt
			light.position = tilt * Vector3(0, -0.24, 0)

func _show(amount: float) -> void:
	light.light_energy = base_energy * amount
	light.visible = amount > 0.004
	if _mesh:
		_mesh.set_instance_shader_parameter(&"lit", amount)

## A starved lamp burns redder as well as dimmer; without that a slow dip looks like the picture's own exposure.
func _redden(amount: float) -> void:
	var c := tone * Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.62, 0.34), clampf(1.0 - amount, 0.0, 1.0))
	light.light_color = c
	if _mesh:
		_mesh.set_instance_shader_parameter(&"lamp", Vector3(c.r, c.g, c.b))

## How far the supply is down at this moment, 0 to 0.75. One brown-out in each SAG_EVERY seconds, never at the
## same point: about two seconds down, a while there, and slower up again.
static func _sag(t: float) -> float:
	var n := floorf(t / SAG_EVERY)
	var x := t - n * SAG_EVERY
	var down := 1.0 + 16.0 * _noise(n * 3.0)
	var up := down + 2.8 + 2.4 * _noise(n * 3.0 + 1.0)
	var depth := 0.5 + 0.25 * _noise(n * 3.0 + 2.0)
	return depth * (smoothstep(down, down + 2.0, x) - smoothstep(up, up + 3.0, x))

static func step(edge: float, x: float) -> float:
	return 1.0 if x >= edge else 0.0

static func _noise(x: float) -> float:
	var i := floorf(x)
	var f := x - i
	var a := fposmod(sin(i * 127.1) * 43758.5, 1.0)
	var b := fposmod(sin((i + 1.0) * 127.1) * 43758.5, 1.0)
	return lerpf(a, b, f * f * (3.0 - 2.0 * f))
