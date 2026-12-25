class_name OnLadders
# For scripts that play with real keys: how to be on a ladder and off it again.

## Press or let go of the button for the ladder in view; call once a tick. True while on it.
static func press(player: Player, ladder: Ladder) -> bool:
	var on := player.motor.mode == PlayerMotor.Mode.LADDER
	if not on and player.interact.target == ladder and Engine.get_physics_frames() % 8 < 4:
		Input.action_press(&"interact")
	else:
		Input.action_release(&"interact")
	return on

## The one that starts beside `at`, or null.
static func beside(player: Player, at: Vector3) -> Ladder:
	for ladder: Ladder in player.get_tree().get_nodes_in_group(&"ladder"):
		if (ladder.line(0.0) - at).length() < 2.2 or ladder.floors() and ladder.to_global(ladder.floors()[0]).distance_to(at) < 2.2:
			return ladder
	return null
