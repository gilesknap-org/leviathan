class_name SurvivorBody extends Node3D
# What a survivor looks like. Uses res://models/people/<id>.glb as soon as it exists (clips idle,
# talk_a, talk_b, listen, wave, startled, work, walk) and a stand-in until then.

const DIR := "res://models/people/"
const ELSEWHERE := {&"tully": "res://models/gear/tully.glb"}
## Clip to use when a model lacks one, best first.
const INSTEAD := {
	&"work": [&"idle"], &"listen": [&"idle"], &"talk_a": [&"talk", &"talk_b", &"idle"], &"talk_b": [&"talk", &"talk_a", &"idle"],
	&"wave": [&"listen", &"idle"], &"startled": [&"alert", &"listen", &"idle"], &"walk": [&"idle"],
}
const ONCE: Array[StringName] = [&"wave", &"startled"]

var who := &""
var tall := 1.75
var wide := 0.5
## 0 to 1, for tests and for anything that wants to follow the voice.
var mouth := 0.0
## Metres a second they walk at: `walk` is played as much faster or slower than it was made.
var pace := 0.0

var _figure: StandIn
var _player: AnimationPlayer
var _pose: HeadPose
var _shapes: Array[Array] = []
var _stride := 0.0

static func model_path(id: StringName) -> String:
	return ELSEWHERE.get(id, "%s%s.glb" % [DIR, id])

static func make(id: StringName) -> SurvivorBody:
	var out := SurvivorBody.new()
	out.who = id
	var spec: Dictionary = StandIn.PEOPLE.get(id, StandIn.PEOPLE[&"olwen"])
	out.tall = spec.tall
	out.wide = spec.wide
	var path := model_path(id)
	if ResourceLoader.exists(path):
		out._use_model((load(path) as PackedScene).instantiate())
	else:
		out._figure = StandIn.make(id)
		out.add_child(out._figure)
	return out

func is_stand_in() -> bool:
	return _figure != null

func _use_model(model: Node3D) -> void:
	add_child(model)
	for found: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		_player = found
		_player.playback_default_blend_time = 0.35
		for clip in _player.get_animation_list():
			_player.get_animation(clip).loop_mode = Animation.LOOP_NONE if StringName(clip) in ONCE else Animation.LOOP_LINEAR
	var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string(model_path(who).get_basename() + ".json"))
	if facts is Dictionary:
		_stride = (facts.get("clips", facts) as Dictionary).get("walk", {}).get("speed", 0.0)
	# A finished face follows its recorded lines by itself; a simpler one opens with the loudness.
	var lips := Lips.give(model, who)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if lips:
			break
		for i in mesh.get_blend_shape_count():
			var shape := String((mesh.mesh as ArrayMesh).get_blend_shape_name(i)).to_lower()
			if "mouth" in shape or "jaw" in shape or "open" in shape:
				_shapes.append([mesh, i])
	for bones: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		_pose = HeadPose.new()
		_pose.name = "HeadPose"
		bones.add_child(_pose)
		_pose.jaws = not lips and _shapes.is_empty()

## Start a clip. Returns its length; `restart` plays it from the beginning even if it is on.
func play(clip: StringName, restart := false) -> float:
	if _figure:
		return _figure.play(clip)
	if not _player:
		return 1.0
	var use := clip
	if not _player.has_animation(use):
		for other: StringName in INSTEAD.get(clip, []):
			if _player.has_animation(other):
				use = other
				break
	if not _player.has_animation(use):
		return 1.0
	_player.speed_scale = pace / _stride if clip == &"walk" and pace > 0.0 and _stride > 0.0 else 1.0
	_player.play(use)
	if restart:
		_player.seek(0.0)
	return _player.get_animation(use).length

## The clip that runs now, or none.
func playing() -> StringName:
	return StringName(_player.current_animation) if _player and _player.is_playing() else &""

## Into the present clip at once, for when nobody saw how they got there.
func settle() -> void:
	if _player:
		_player.advance(0.4)

## What they do when they have nothing left to say.
func farewell() -> StringName:
	return &"wave" if who in [&"kit", &"dobbs", &"tully"] else &"listen"

func clip(named: StringName) -> Animation:
	return _player.get_animation(named)

## More clips for this figure, from another file with the same skeleton.
func learn(path: String) -> void:
	if not _player or _player.has_animation_library(&"more"):
		return
	var from: Node = (load(path) as PackedScene).instantiate()
	var clips: AnimationPlayer = from.find_children("*", "AnimationPlayer", true, false)[0]
	_player.add_animation_library(&"more", clips.get_animation_library(&""))
	from.free()

func look(at: Vector3, amount: float, delta: float) -> void:
	if at == Vector3.INF:
		amount = 0.0
		at = global_position - global_basis.z
	var from := global_position + Vector3.UP * tall * 0.92
	var way := (global_basis.inverse() * (at - from)).normalized()
	var yaw := atan2(-way.x, -way.z)
	var pitch := asin(clampf(way.y, -1.0, 1.0))
	# Nobody looks over their own shoulder.
	if absf(yaw) > 1.9:
		amount = 0.0
	yaw = clampf(yaw, -1.15, 1.15) * amount
	pitch = clampf(pitch, -0.5, 0.75) * amount
	if _figure:
		_figure.look = _figure.look.lerp(Vector2(yaw, pitch), 1.0 - exp(-5.0 * delta))
	elif _pose:
		_pose.look = _pose.look.lerp(Vector2(yaw, pitch), 1.0 - exp(-5.0 * delta))

## Bend forward from the chest, in radians: over a table.
func bow(amount: float, delta: float) -> void:
	if _pose:
		_pose.bow = lerpf(_pose.bow, amount, 1.0 - exp(-3.5 * delta))

func speak(loudness: float) -> void:
	mouth = loudness
	if _figure:
		_figure.mouth = loudness
	for row in _shapes:
		(row[0] as MeshInstance3D).set_blend_shape_value(row[1], loudness)
	if _pose:
		_pose.jaw = loudness
