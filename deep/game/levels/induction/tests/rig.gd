extends "res://coop/puzzles/tests/net_rig.gd"
# As in coop_test, but it also works before anybody has been given a tool.

func _physics_process(_delta: float) -> void:
	if not Coop.guest or Engine.get_physics_frames() % 2:
		return
	if _seen > _done and not pilot.using():
		_done = _seen
	var t := LineTool.of(pilot.player)
	var f := ForkTool.of(pilot.player)
	Coop.ask(self, &"here", [t != null and t.hanging, t != null and t.braced, _name(t.target) if t else "",
		f.note if f else "", _name(f.target) if f else "", _done], true)
