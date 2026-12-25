class_name EngineGrazer extends Node3D
# A warden with nothing to defend. It grazes. The small one looks up when the player comes by.

@export var small := false

var _player: AnimationPlayer
var _body: Node3D
var _seen := false

func _ready() -> void:
	var path := "res://models/people/biscuit.glb" if small else "res://models/creatures/warden.glb"
	var stands_in := small and not ResourceLoader.exists(path)
	if stands_in:
		path = "res://models/creatures/warden.glb"
	if not ResourceLoader.exists(path):
		return
	# They stand in the garden, minutes away from where anybody begins, and behind whoever begins again ashore
	if Game.flag(&"l5_out"):
		return
	var scene := await EngineLater.fetch(path)
	if not scene or not is_inside_tree():
		return
	_body = scene.instantiate()
	if stands_in:
		_body.scale = Vector3.ONE * 0.27
	add_child(_body)
	for found: AnimationPlayer in _body.find_children("*", "AnimationPlayer", true, false):
		_player = found
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 80.0
	_play([&"graze", &"idle"])

func _play(clips: Array) -> void:
	if not _player:
		return
	for clip: StringName in clips:
		if _player.has_animation(clip):
			_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			_player.play(clip, 0.5)
			_player.seek(randf() * _player.current_animation_length)
			return

func _process(delta: float) -> void:
	var level := Game.level as Level
	if not small or not level or not level.player:
		return
	var to := level.player.global_position - global_position
	if to.length() < 14.0:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 3.0)
		if not _seen and to.length() < 9.0:
			_seen = true
			Sfx.play(&"warden_song", global_position, -8.0, 2.1)
			if _body:
				var hop := create_tween().set_loops(3)
				hop.tween_property(_body, "position:y", 0.28, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				hop.tween_property(_body, "position:y", 0.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
