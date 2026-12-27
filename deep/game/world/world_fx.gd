class_name WorldFx extends Node3D
# One per level. Keeps the pulse, breath and tide, eases the environment by place, hands out shadow slots,
# switches power circuits, and drops dust when the thump comes. Everything else reads its statics or signals.

## The thump. strength 0 to 1 is how much the level lets you notice.
signal beat(strength: float)

## Seconds in which the moon goes out behind somebody who comes indoors.
const MOON_OUT := 0.25

@export var environment: WorldEnvironment
@export var preset := "station"
## Seconds between thumps.
@export var interval := 9.0
## How strongly lamps sway, dust falls and light dips. Level 1 is about 0.35.
@export_range(0.0, 1.0) var strength := 0.35
## Seconds for a full breath in and out; 0 for none. Phase starts with the level.
@export var breath_period := 0.0
## The knock itself: thump_far, thump_mid or thump_near (docs/AUDIO.md). Empty if the level plays its own.
@export var thump_sound := &""
@export var thump_db := -6.0
@export var tide_period := 0.0
@export var tide_height := 0.0
@export var dust := 0.5
@export var ceiling_dust := true
## 1: rain gets to what is made to be wet, and puddles hold a little of the sky. 0: neither, as in a cave. Below 0: whichever the environment has.
@export var open_sky := -1.0
## [{preset, lo, hi, fade}] boxes, later ones win.
@export var places: Array[Dictionary] = []

static var current: WorldFx
static var pulse := 0.0
static var breath := 0.0
static var tide := 0.0

var time := 0.0
var since := 0.0
## Set false to hold the world's heart still (level 5).
var beating := true
var _looks := {}
var _from := {}
var _to := ""
var _fade := 1.0
var _fade_time := 1.5
var _moon := -1.0
var _live: Dictionary
var _scan := 0.0
var _motes: GPUParticles3D
var _mist: ShaderMaterial
var _falls: Array[GPUParticles3D] = []
var _circuits := {}
var _swaps := {}
var _tidal := {}
var _lifted := {}

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null
		pulse = 0.0

func _ready() -> void:
	_live = WorldLook.PRESETS[preset].duplicate()
	_to = preset
	if environment:
		# The level was saved with the numbers of the day it was built
		WorldLook.blend(environment.environment, _live, _live, 1.0)
	Quality.refresh(get_tree())
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.changed.connect(func(key: StringName) -> void:
			if key == &"quality":
				Quality.refresh(get_tree()))
		if environment:
			settings.apply_environment(environment.environment)
	add_to_group(&"world_quality")
	_find_shore()
	var above := environment and environment.environment.background_mode == Environment.BG_SKY
	RenderingServer.global_shader_parameter_set(&"open_sky", open_sky if open_sky >= 0.0 else float(above))
	# Water and anything afloat in group "tidal" rides the tide
	for node: Node3D in get_tree().get_nodes_in_group(&"tidal"):
		_tidal[node] = node.position.y
	_make_dust()
	_make_mist()

## Tells the shaders where the sea is, for the tide's line on rock and timber.
func _find_shore() -> void:
	var box := Vector4(0, 0, -1000, -1000)
	var height := -1000.0
	for node: Node in get_tree().get_nodes_in_group(&"water"):
		if node is MeshInstance3D and node.get_meta(&"kind", &"") == &"sea":
			var sea: AABB = node.global_transform * (node as MeshInstance3D).get_aabb()
			# The rest is laid round the smallest, out where nobody goes
			if height > -1000.0 and sea.size.x > box.z - box.x:
				continue
			box = Vector4(sea.position.x, sea.position.z, sea.end.x, sea.end.z)
			height = node.global_position.y
	RenderingServer.global_shader_parameter_set(&"shore_box", box)
	RenderingServer.global_shader_parameter_set(&"shore_height", height)

## Something else than the tide has a hand in this water: so much higher than it would be.
func lift(node: Node3D, by: float) -> void:
	_lifted[node] = by

func quality_changed() -> void:
	if _motes:
		_motes.amount_ratio = Quality.get_value("particles")

func _process(delta: float) -> void:
	time += delta
	if beating:
		since += delta
		if since >= interval:
			since -= interval
			_thump()
	pulse = _envelope(since) if beating else move_toward(pulse, 0.0, delta)
	breath = sin(time * TAU / breath_period) if breath_period > 0.0 else 0.0
	tide = sin(time * TAU / tide_period) * tide_height * 0.5 if tide_period > 0.0 else 0.0
	RenderingServer.global_shader_parameter_set(&"pulse", pulse * lerpf(0.4, 1.0, strength))
	RenderingServer.global_shader_parameter_set(&"breath", breath)
	RenderingServer.global_shader_parameter_set(&"tide", tide)
	var gloom := Color(_live.ambient).srgb_to_linear() * float(_live.ambient_energy) * 3.5
	RenderingServer.global_shader_parameter_set(&"gloom", Vector3(gloom.r, gloom.g, gloom.b))
	if _mist:
		_mist.set_shader_parameter(&"density", _live.volume)
		_mist.set_shader_parameter(&"tint", Color(_live.volume_color))
	for node: Node3D in _tidal:
		node.position.y = _tidal[node] + tide + _lifted.get(node, 0.0)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.2
		_share_shadows()
		_find_place()
	_ease(delta)
	var cam := get_viewport().get_camera_3d()
	if cam and _motes:
		_motes.global_position = cam.global_position - cam.global_basis.z * 4.0

## Two soft knocks, lub and dub, then nothing.
static func _envelope(t: float) -> float:
	return clampf(exp(-pow((t - 0.10) / 0.09, 2.0)) + 0.55 * exp(-pow((t - 0.46) / 0.13, 2.0)) if t < 1.2 else 0.0, 0.0, 1.0)

## Beats now, out of turn and as hard as you like, and counts the next interval from here.
func knock(force: float) -> void:
	since = 0.0
	var usual := strength
	strength = force
	_thump()
	await get_tree().create_timer(1.2, false).timeout
	strength = usual

func _thump() -> void:
	beat.emit(strength)
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var sfx := get_node_or_null("/root/Sfx")
	if thump_sound and sfx:
		# Wind and rain cover most of it out of doors
		sfx.play(thump_sound, null, thump_db + 12.0 * maxf(strength - 0.5, 0.0) - (9.0 if WorldLook.PRESETS[_to].get("sky", false) else 0.0))
	for lamp: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		if lamp._hang and lamp.global_position.distance_squared_to(cam.global_position) < 900.0:
			lamp.sway(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 0.34 * strength)
	if ceiling_dust:
		_drop_dust(cam)

## Puffs from the ceiling near the camera.
func _drop_dust(cam: Camera3D) -> void:
	var space := get_world_3d().direct_space_state
	for fall in _falls:
		var at := cam.global_position - cam.global_basis.z * randf_range(2.0, 7.0) + cam.global_basis.x * randf_range(-3.0, 3.0)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, cam.global_position.y, at.z), Vector3(at.x, cam.global_position.y + 9.0, at.z), 1)
		var hit := space.intersect_ray(ray)
		if hit:
			fall.global_position = hit.position - Vector3(0, 0.05, 0)
			fall.amount_ratio = clampf(0.25 + strength, 0.0, 1.0)
			fall.restart()

func _make_mist() -> void:
	var v := FogVolume.new()
	v.shape = RenderingServer.FOG_VOLUME_SHAPE_WORLD
	_mist = ShaderMaterial.new()
	_mist.shader = load("res://world/shaders/mist.gdshader")
	_mist.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
	v.material = _mist
	add_child(v)

## Rain washes the dust out of the air.
func dusty(on: bool) -> void:
	if _motes:
		_motes.visible = on

func _make_dust() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if dust > 0.0:
		_motes = WorldEffect.motes(int(420 * dust))
		_motes.amount_ratio = Quality.get_value("particles")
		add_child(_motes)
	for i in 3:
		var f := WorldEffect.dust_fall()
		add_child(f)
		_falls.append(f)

# ---- Power ---------------------------------------------------------------------------------

## Switch a circuit. cascade: seconds over which lamps come on, nearest to `from` first; late: seconds before the first does.
func set_power(circuit: String, on: bool, cascade := 0.0, from := Vector3.ZERO, late := 0.0) -> void:
	_circuits[circuit] = on
	# LightFixtures and WorldEffects
	for part: Node3D in get_tree().get_nodes_in_group("circuit_" + circuit):
		part.call("power", on, late + cascade * clampf(part.global_position.distance_to(from) / 60.0, 0.0, 1.0) if cascade > 0.0 else late)

func has_power(circuit: String) -> bool:
	return _circuits.get(circuit, false)

## Everywhere `old` was the preset, use `new` from now on (emergency light to full power).
func swap_look(old: String, new: String, seconds := 3.0) -> void:
	_swaps[old] = new
	_fade_time = seconds
	_go(_swaps.get(_to, _to), seconds)

# ---- Environment ---------------------------------------------------------------------------

func _find_place() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or not environment:
		return
	var want := preset
	var fade := 1.5
	for p in places:
		if AABB(p.lo, p.hi - p.lo).has_point(cam.global_position):
			want = p.preset
			fade = p.fade
	want = _swaps.get(want, want)
	if want != _to:
		_go(want, fade if time > 0.5 else 0.0)

func _go(want: String, seconds: float) -> void:
	if want == _to:
		return
	_from = _live.duplicate()
	_to = want
	_fade = 0.0
	_fade_time = maxf(seconds, 0.01)

func _ease(delta: float) -> void:
	if _fade >= 1.0 or not environment:
		return
	_fade = minf(1.0, _fade + delta / _fade_time)
	var to: Dictionary = WorldLook.PRESETS[_to]
	WorldLook.blend(environment.environment, _from, to, _fade)
	for k: String in to:
		if to[k] is float and k != "sky":
			_live[k] = lerpf(_from.get(k, 0.0), to[k], _fade)
		elif to[k] is String:
			_live[k] = Color(_from[k]).lerp(Color(to[k]), _fade).to_html(false)
	# Indoors the moon goes out in a moment, not with the rest: it shines through roofs, and lights every dot of the picture for nothing
	var sun := get_node_or_null("Moon") as DirectionalLight3D
	if sun:
		if _moon < 0.0:
			_moon = sun.light_energy
		var left := 1.0
		if not WorldLook.PRESETS[_to].get("sky", false):
			left = 0.0 if _fade >= 1.0 or not sun.visible else minf(sun.light_energy / _moon, maxf(0.0, 1.0 - _fade * _fade_time / MOON_OUT))
		sun.light_energy = _moon * left
		sun.visible = left > 0.0

## The nearest lamps that want shadows get them, up to the tier's limit.
func _share_shadows() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var limit: float = Quality.get_value("shadow_range")
	var found: Array = []
	for lamp: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		if not lamp.wants_shadow:
			continue
		var to := lamp.global_position - cam.global_position
		var d := to.length()
		if lamp.light is SpotLight3D:
			d -= (lamp.light as SpotLight3D).spot_range * 0.5
		if to.dot(-cam.global_basis.z) < 0.0:
			d += 6.0
		if lamp.light.shadow_enabled:
			d -= 2.0
		d /= lamp.priority
		if d < limit and lamp.light.visible:
			found.append([d, lamp])
		elif lamp.light.shadow_enabled:
			lamp.light.shadow_enabled = false
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in found.size():
		var light: Light3D = found[i][1].light
		var on := i < int(Quality.get_value("shadows"))
		# Even setting what is set already has Godot draw all shadows of the lamp again
		if light.shadow_enabled != on:
			light.shadow_enabled = on
