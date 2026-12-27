class_name BiscuitModel extends Node3D
# What Biscuit looks like. Uses res://models/people/biscuit.glb when it is there; until then a warden, very much reduced.
# Clips are asked for by the real model's names and fall back to the nearest the stand-in has, helped out by hand.

const REAL := "res://models/people/biscuit.glb"
const STAND_IN := "res://models/creatures/warden.glb"
const SMALL := 0.19
const LOOPS: Array[StringName] = [&"idle", &"idle_curious", &"walk", &"run", &"sit", &"sleep", &"curl", &"scared", &"point"]
## clip: [the stand-in's clip, how fast]
const NEAR := {idle_curious = [&"idle", 1.5], sit = [&"idle", 0.7], sleep = [&"idle", 0.35], sniff = [&"walk", 0.35], point = [&"idle", 0.2], steal = [&"alert", 1.6], happy = [&"alert", 1.8],
	scared = [&"idle", 3.0], curl = [&"idle", 0.4], uncurl = [&"spawn", 2.5], stroke = [&"bow", 1.3], jump = [&"run", 0.6], shake = [&"hit", 1.6]}
## Metres a second the walk and run clips are made for.
const WALK := 1.1
const RUN := 4.6
## The colour of the frills says how it feels.
const MOODS := {calm = Color("7fe8d8"), curious = Color("ffe08a"), happy = Color("ffa24d"), afraid = Color("6a7cff"), sleepy = Color("3f7f8c")}

var player: AnimationPlayer
var bones: PuppyBones
var real := false
var clip := &""
var mood_now := "calm"
## How fast the clip was asked for.
var pace := 1.0
var _scene: Node3D
var _glow: Array[StandardMaterial3D] = []
var _light := OmniLight3D.new()
var _mood := Color("7fe8d8")
var _want := Color("7fe8d8")
var _pose := Vector3.ZERO     # drop, pitch, squash: how the stand-in sits, sleeps and curls
var _time := 0.0
## Somewhere in the world to look at, or INF.
var watching := Vector3.INF

func _ready() -> void:
	real = ResourceLoader.exists(REAL)
	_scene = (load(REAL if real else STAND_IN) as PackedScene).instantiate()
	add_child(_scene)
	if not real:
		_scene.scale = Vector3.ONE * SMALL
	var found := _scene.find_children("*", "AnimationPlayer", true, false)
	if found:
		player = found[0]
		player.playback_default_blend_time = 0.18
		for c in LOOPS:
			if player.has_animation(c):
				player.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	for s: Skeleton3D in _scene.find_children("*", "Skeleton3D", true, false):
		if not real:
			bones = PuppyBones.new()
			s.add_child(bones)
	for m: MeshInstance3D in _scene.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 120.0
		for i in m.mesh.get_surface_count():
			var paint := m.get_active_material(i) as StandardMaterial3D
			if paint and paint.emission_enabled:
				paint = paint.duplicate()
				m.set_surface_override_material(i, paint)
				_glow.append(paint)
	_light.omni_range = 1.8
	_light.light_energy = 0.35
	_light.position = Vector3(0, 0.55, -0.2)
	add_child(_light)
	play(&"idle")

## Returns how long the clip lasts, as played.
func play(next: StringName, speed := 1.0) -> float:
	var use := next
	var rate := speed
	pace = speed
	if player and not player.has_animation(use):
		var other: Array = NEAR.get(String(next), [&"idle", 1.0])
		use = other[0]
		rate *= other[1]
	if clip != next:
		clip = next
		if player and player.has_animation(use):
			player.play(use, -1.0, rate)
	elif player:
		player.speed_scale = 1.0 if next not in [&"walk", &"run"] else speed
	return player.get_animation(use).length / maxf(rate, 0.1) if player and player.has_animation(use) else 1.0

func feel(mood: String) -> void:
	mood_now = mood
	_want = MOODS.get(mood, MOODS.calm)

func _process(delta: float) -> void:
	_time += delta
	_mood = _mood.lerp(_want, 1.0 - exp(-4.0 * delta))
	var quick := 6.0 if _want == MOODS.happy else 2.2
	var beat := 0.75 + 0.35 * sin(_time * quick)
	for m in _glow:
		m.emission = _mood
		m.emission_energy_multiplier = 1.6 * beat
	_light.light_color = _mood
	_light.light_energy = 0.4 * beat
	if real:
		return
	# The stand-in has no sit, sleep or curl of its own
	var goal := Vector3.ZERO
	match clip:
		&"sit": goal = Vector3(-0.05, 0.28, 0.0)
		&"sleep": goal = Vector3(-0.17, 0.0, 0.3)
		&"curl": goal = Vector3(-0.15, -0.5, 0.45)
		&"scared": goal = Vector3(-0.08, -0.1, 0.15)
		&"sniff": goal = Vector3(-0.02, -0.25, 0.0)
	_pose = _pose.lerp(goal, 1.0 - exp(-9.0 * delta))
	_scene.position.y = _pose.x + (0.02 * sin(_time * 38.0) if clip in [&"scared", &"shake"] else 0.0)
	_scene.rotation.x = _pose.y
	_scene.scale = Vector3(1.0 + _pose.z * 0.3, 1.0 - _pose.z, 1.0 - _pose.z * 0.5) * SMALL
	# A run with too much foot in it
	_scene.rotation.z = sin(_time * 13.0) * 0.10 if clip == &"run" else sin(_time * 7.0) * 0.05 if clip == &"walk" else 0.0
	if bones:
		var to := Vector2.ZERO
		if watching != Vector3.INF and clip not in [&"sleep", &"curl"]:
			var local := global_transform.affine_inverse() * watching - Vector3(0, 0.55, 0)
			to = Vector2(clampf(atan2(-local.x, -local.z), -1.0, 1.0), clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.6))
		bones.look = bones.look.lerp(to, 1.0 - exp(-6.0 * delta))
		bones.tilt = lerpf(bones.tilt, 0.42 if clip in [&"idle_curious", &"stroke"] else 0.0, 1.0 - exp(-5.0 * delta))
