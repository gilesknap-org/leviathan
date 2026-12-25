extends Node
# In the Garden the hands are down, also after a quiet room has drawn the weapon again on the way out.

var bad: Array[String] = []

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func run() -> Array[String]:
	Game.checkpoint_id = "Play/Lip"
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	var garden: Level = load("res://levels/garden/garden.tscn").instantiate()
	add_child(garden)
	await ticks(20)
	var arms := garden.player.arsenal
	if not garden.get(&"_lowered"):
		bad.append("the hands are not down to begin with")
	arms._equip(arms.current)
	if garden.get(&"_lowered"):
		bad.append("a weapon drawn on leaving the quiet room stays up, and cannot fire")
	Story.stop()
	garden.queue_free()
	await ticks(2)
	Game.reached = []
	Game.checkpoint_id = ""
	Game.objective = ""
	Game.flags = {warden_truce = false, revealed = false}
	return bad
