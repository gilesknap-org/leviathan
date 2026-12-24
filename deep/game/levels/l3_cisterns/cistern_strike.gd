class_name CisternStrike extends Interactable
# Vance's fork against the wall. The next beat answers it.

func _ready() -> void:
	super()
	once = true
	if Game.flag(&"l3_wall_open"):
		enabled = false

func _use(_player: Player) -> void:
	enabled = false
	var wall: CisternMembrane = Game.level.find_child("Wall", true, false)
	CisternSound.once("fork", self, 2.0, 8.0)
	wall.ring()
	await get_tree().create_timer(2.8, false).timeout
	if CisternPuzzle.built("cards") and not Game.flag(&"puzzle_cards"):
		# It hears, but one note is not a word yet
		wall.ring()
		Game.set_objective("Read Vance's word cards")
		while not Game.flag(&"puzzle_cards"):
			await Game.flag_changed
		Game.set_objective("Strike the fork at the wall")
		spent = false
		enabled = true
		return
	CisternSound.once("answer", wall, 4.0, 16.0)
	if WorldFx.current:
		var limit := create_tween()
		limit.tween_interval(9.5)
		while limit.is_running() and WorldFx.pulse < 0.5:
			await get_tree().process_frame
	wall.ring()
	Game.set_objective("Follow the passage")
	wall.part()
