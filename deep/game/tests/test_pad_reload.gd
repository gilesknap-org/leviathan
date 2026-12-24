extends Node
# Controller only: rebinding cannot steal the look stick, and a sealed door does not eat the reload button.

var bad: Array[String] = []
var arena: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open_arena() -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], loaded = {rivet_gun = 12}, reserve = {rivets = 40}})
	Game.reached = ["x"]
	arena = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	await ticks(3)

func close_arena() -> void:
	Game.reached = []
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	arena.queue_free()
	await ticks(2)

func run() -> Array[String]:
	await open_arena()
	var row := BindRow.new(&"jump")
	add_child(row)
	row._listen(1)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 0.9
	row._input(stick)
	check(_pad_code(&"look_right") == "a2+",
		"nudging the stick while rebinding takes 'look right' away, and no menu row can give it back")
	Settings.reset_bindings()
	row.queue_free()
	var player := arena.player
	player.invulnerable = true
	var door := Door.new()
	door.position = player.global_position + Vector3(0, 0, -1.2)
	arena.add_child(door)
	door.seal(true)
	await ticks(8)
	check(player.interact._text == "Sealed", "the door is not in view")
	check(not player.interact.busy(), "looking at a sealed door blocks reloading on a controller")
	await close_arena()
	return bad

func _pad_code(action: StringName) -> Variant:
	for event in InputMap.action_get_events(action):
		if Controls.is_pad_event(event):
			return Controls.encode(event)
	return null
