extends "res://tests/balance_pump_bot.gd"
# The average bot, but it also fires when it is only roughly on target, as people do in a hurry: about half of its rivets miss.

var slack := 3.0

func _shoot(delta: float) -> void:
	super(delta)
	if _trigger > 0.0 or not is_instance_valid(_target) or not _known.has(_target) or not _known[_target].clear or _armoured(_target) \
			or player.arsenal.loaded() == 0 or player.arsenal.reloading():
		return
	var to := _target.aim_point() - player.view.aim_origin()
	if to.length() < 38.0 and player.view.forward().angle_to(to.normalized()) < (atan2(_target.aim_radius() * 1.25, to.length()) + deg_to_rad(0.6)) * slack:
		_mouse(MOUSE_BUTTON_LEFT, true)
		_firing = true
		_trigger = _p.trigger * _rng.randf_range(0.85, 1.35)
