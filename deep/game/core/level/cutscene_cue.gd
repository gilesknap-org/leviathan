class_name CutsceneCue extends Node
# Makes something happen during a Cutscene: an animation, a move, a sound, a flag or a call.

## Seconds after the start, or after `on_line` begins when that is set.
@export var at := 0.0
@export var on_line := &""
@export var target: Node
## Played on the target's AnimationPlayer (found anywhere under it).
@export var animation := &""
## Glide the target to this marker.
@export var move_to: Node3D
@export var move_time := 2.0
@export var sound := &""
@export var flag := &""
@export var method := &""
## Also happens if the player skips the scene.
@export var fire_on_skip := true

var done := false

func fire(delay := 0.0) -> void:
	done = true
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	var spot := target as Node3D
	if animation and target:
		var found := target.find_children("*", "AnimationPlayer", true, false)
		if target is AnimationPlayer:
			found = [target]
		for player: AnimationPlayer in found:
			if player.has_animation(animation):
				player.play(animation, 0.2)
				break
	if move_to and spot:
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(spot, "global_transform", move_to.global_transform, move_time)
	if sound:
		Sfx.play(sound, spot.global_position if spot else null)
	if flag:
		Game.set_flag(flag)
	if method and target and target.has_method(method):
		target.call(method)
