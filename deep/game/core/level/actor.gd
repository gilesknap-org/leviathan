class_name Actor extends Node3D
# Somebody on a cutscene's set: a rigged model that plays clips, turns its head and speaks its lines.

const TALK: Array[StringName] = [&"talk_a", &"talk_b"]

var player: AnimationPlayer
var skeleton: Skeleton3D
## What it does when it is not speaking.
var rest := &"idle"

var _facts := {}
var _look: LookAtModifier3D
var _eye: OmniLight3D
var _speaking := 0.0
var _clock := 0.0
var _turn := 0
var _busy := 0.0
var _path := PackedVector3Array()
var _pace := 0.0

func setup(path: String) -> void:
	var body: Node3D = (load(path) as PackedScene).instantiate()
	add_child(body)
	var found := body.find_children("*", "AnimationPlayer", true, false)
	player = found[0] if found else null
	found = body.find_children("*", "Skeleton3D", true, false)
	skeleton = found[0] if found else null
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json"))
	_facts = read if read is Dictionary else {}
	for clip: String in _facts.get("clips", {}):
		if player and player.has_animation(clip) and _facts.clips[clip].get("loop", false):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var eye := body.find_child("eye_light", true, false) as Node3D
	if eye:
		_eye = OmniLight3D.new()
		_eye.light_color = Color("ffd9a0")
		_eye.light_energy = 0.3
		_eye.omni_range = 1.6
		eye.add_child(_eye)
	play(rest, 0.0)

func play(clip: StringName, blend := 0.35, speed := 1.0) -> void:
	if not player or not player.has_animation(clip):
		return
	player.play(clip, blend, speed)
	var whole := player.get_animation(clip)
	_busy = 0.0 if whole.loop_mode == Animation.LOOP_LINEAR else whole.length / speed

## Darken the paint, for sets lit far brighter than white can take.
func dim(share: float) -> void:
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var was := m.get_active_material(i) as BaseMaterial3D
			if was:
				var paint: BaseMaterial3D = was.duplicate()
				paint.albedo_color = Color(was.albedo_color * share, was.albedo_color.a)
				paint.metallic_specular *= share
				m.set_surface_override_material(i, paint)

## Change what it goes back to.
func settle_into(clip: StringName, blend := 0.5) -> void:
	rest = clip
	play(clip, blend)

## A line has begun: this one speaks, or listens.
func line(mine: bool, seconds: float) -> void:
	if not mine:
		return
	_speaking = seconds
	if _busy <= 0.0 and rest != &"sit" and _pace <= 0.0:
		_turn += 1
		play(TALK[_turn % 2])

## Walk through points on the floor, in the set's space.
func walk(points: PackedVector3Array, clip := &"walk") -> void:
	_path = points
	_pace = _facts.get("clips", {}).get(String(clip), {}).get("speed", 0.8) * scale.x
	play(clip, 0.3)

func _process(delta: float) -> void:
	_clock += delta
	_busy = maxf(_busy - delta, 0.0)
	if _speaking > 0.0:
		_speaking -= delta
		if _speaking <= 0.0 and _busy <= 0.0 and _pace <= 0.0:
			play(rest)
	elif _busy <= 0.0 and _pace <= 0.0 and player and not player.is_playing():
		play(rest)
	if _eye:
		var voice := (0.6 + 0.4 * sin(_clock * 23.0) * sin(_clock * 9.1)) if _speaking > 0.0 else 0.25
		_eye.light_energy = lerpf(_eye.light_energy, voice * 1.4, 1.0 - exp(-18.0 * delta))
	if _pace > 0.0:
		var to := _path[0] - position
		to.y = 0.0
		if to.length() < 0.06:
			_path.remove_at(0)
			if _path.is_empty():
				_pace = 0.0
				play(rest)
			return
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
		position += to.normalized() * minf(_pace * delta, to.length())
