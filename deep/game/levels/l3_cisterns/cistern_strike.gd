class_name CisternStrike extends Interactable
# Vance's fork against the wall. The next beat answers the first strike; whoever goes on striking every nine
# seconds, as she asks, only makes the wall ring again.

var _heard := false

func _ready() -> void:
	super()
	if Game.flag(&"l3_wall_open"):
		enabled = false

func _use(_player: Player) -> void:
	var wall: CisternMembrane = Game.level.get_node("Play/Wall")
	Coop.tell(self, &"fork")
	if _heard:
		return
	_heard = true
	await get_tree().create_timer(2.8, false).timeout
	Coop.tell(self, &"answer")
	if WorldFx.current:
		var limit := create_tween()
		limit.tween_interval(9.5)
		while limit.is_running() and WorldFx.pulse < 0.5:
			await get_tree().process_frame
	enabled = false
	Game.set_objective("Follow the passage")
	Coop.tell(self, &"open")

func coop_told(what: StringName, _value: Variant) -> void:
	var wall: CisternMembrane = Game.level.get_node("Play/Wall")
	match what:
		&"fork":
			CisternSound.once("fork", self, 2.0, 8.0)
			wall.ring()
		&"answer":
			CisternSound.once("answer", wall, 4.0, 16.0)
		&"open":
			wall.ring()
			wall.part()
