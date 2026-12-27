extends Node
# A hunter comes into a quiet room after one player: the weapon comes up, also out of a hand that is on a piece, the shots go to the
# hunter and not to the puzzle, the weapon rests again, and the puzzle is where it was and can be finished.
#   run.sh test quiet_rooms        ROOMS=railway,boiler for some of them

const ROOMS := ["post_1", "boiler", "railway", "post_2", "rhythm"]
## A piece to have in the hand.
const PIECES := {post_1 = "", boiler = "", railway = "Turntable", post_2 = "Slab_0", rhythm = ""}

var bad: Array[String] = []
var stage: PuzzleStage
var room: QuietPuzzle
var player: Player
var id := ""
var lost := 0.0

func check(ok: bool, what: String) -> bool:
	if not ok:
		bad.append("%s: %s" % [id, what])
	return ok

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func until(what: Callable, longest: float) -> bool:
	var end := Time.get_ticks_msec() + int(longest * 1000.0)
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().physics_frame
	return true

# ---- hands -------------------------------------------------------------

func fire(on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	Input.parse_input_event(e)

func key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func look(at: Vector3) -> void:
	var to := at - player.view.aim_origin()
	player.view.yaw = atan2(-to.x, -to.z)
	player.view.pitch = atan2(to.y, Vector2(to.x, to.z).length())

func put(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()

func click() -> void:
	fire(true)
	await wait(0.08)
	fire(false)
	await wait(0.2)

func middle(p: PuzzlePiece) -> Vector3:
	return p.global_transform * p.box.get_center()

## Stand before a piece and look at it.
func face(p: PuzzlePiece) -> bool:
	for far: float in [1.5, 1.1, 1.9]:
		var at := middle(p)
		put(room.to_global(room.stand_for(p)) + Vector3.UP * 0.05 if room.has_method(&"stand_for") else Vector3(at.x, 0.05, at.z + far))
		for i in 20:
			look(middle(p))
			await get_tree().physics_frame
			if room.aimed == p and player.interact.target == p:
				return true
	return false

# ---- one room ----------------------------------------------------------

func open(which: String) -> void:
	id = which
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	Game.level_id = &"puzzle_stage"
	Game.reached = ["x"]
	Game.loadout = Loadout.from_dict({weapons = ["spanner", "rivet_gun"], current = "rivet_gun", reserve = {rivets = 120}, loaded = {rivet_gun = 12}})
	PuzzleStage.wanted = which
	stage = load("res://puzzles/test/stage.tscn").instantiate()
	add_child(stage)
	for i in 5:
		await get_tree().physics_frame
	room = stage.puzzle()
	player = stage.player
	lost = 0.0
	player.health = 1000.0
	put(Vector3(0, 0.05, -2.0))
	await wait(1.0)

func close() -> void:
	fire(false)
	key(KEY_E, false)
	stage.queue_free()
	await wait(0.2)

func hunter(kind: String, at: Vector3) -> Enemy:
	var e: Enemy = load("res://enemies/%s.tscn" % kind).instantiate()
	stage.add_child(e)
	e.global_position = at
	e.reset_physics_interpolation()
	e.alert(player.global_position)
	return e

func state() -> String:
	var s: Dictionary = room.save_state()
	return JSON.stringify([s.get("places"), s.get("more")])

func rounds() -> int:
	return player.arsenal.loaded() + player.arsenal.reserve()

func up() -> bool:
	return player.arsenal._ready_to_fire()

func kill(e: Enemy, longest := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(longest * 1000.0)
	while is_instance_valid(e) and e.alive and Time.get_ticks_msec() < end:
		look(e.aim_point())
		await get_tree().physics_frame
		look(e.aim_point())
		await click()
	return not is_instance_valid(e) or not e.alive

func hunted(which: String) -> void:
	await open(which)
	player.arsenal.select(&"rivet_gun")
	await wait(1.0)
	var had := rounds()
	if not check(had > 0 and player.arsenal.current == &"rivet_gun", "no loaded gun to try this with"):
		await close()
		return
	await click()
	check(rounds() == had and not up(), "the weapon does not rest while nothing hunts")
	var named: String = PIECES[which]
	var p: PuzzlePiece = room.piece(named) if named else room.next_move()[0] if room.next_move() else room.pieces[0]
	if not check(await face(p), "no way to get %s in view" % p.name):
		await close()
		return
	var place := p.value
	key(KEY_E, true)
	await wait(0.4)
	var keeps := not p is KeyPiece
	check(not keeps or p.held, "%s is not in the hand" % p.name)
	var e := hunter("host", Vector3(0, 0.1, 3.0))
	check(await until(func() -> bool: return up(), 8.0), "hunted, and the weapon stays down (the hunter at %s)" % room.to_local(e.global_position))
	key(KEY_E, false)
	await wait(0.6)
	check(p.value == place, "%s was at %d when the hand took it, and is at %d with the weapon up" % [p.name, place, p.value])
	check(player.controlled, "the hand is still on %s" % p.name)
	await room._until_still()
	var was := state()
	had = rounds()
	look(middle(p))
	await get_tree().physics_frame
	await click()
	check(rounds() < had, "looking at %s one cannot fire" % p.name)
	check(state() == was, "a shot moves the puzzle: %s, then %s" % [was, state()])
	check(await kill(e), "it cannot be killed in here")
	# Now and then something small creeps out of a dead host, and that hunts as well
	await wait(1.5)
	for small: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(small) and small.alive:
			check(await kill(small), "what came out of it cannot be killed")
	var hurt := 1000.0 - player.health
	print("      %s: %s in the hand, %d rounds, %.0f health lost" % [which, p.name, had - rounds(), hurt])
	await wait(6.0)
	had = rounds()
	var calm := state()
	check(calm == was or which == "rhythm", "the fight has moved the puzzle: %s, then %s" % [was, calm])
	put(Vector3(0, 0.05, -1.5))
	look(Vector3(0, 1.6, 5.0))
	await click()
	check(not up() and rounds() == had, "the weapon does not rest again")
	if which == "railway":
		await ride()
		await doorway()
	if check(await face(p), "%s is not to be reached after the fight" % p.name):
		var before := p.value
		var pressed := [false]
		p.used.connect(func(_who: Player) -> void: pressed[0] = true, CONNECT_ONE_SHOT)
		await click()
		check(pressed[0], "the fire button does not move %s again (%d)" % [p.name, before])
	await room._until_still()
	room.solve()
	check(await until(func() -> bool: return room.is_solved, 100.0), "it cannot be finished any more: %s" % state())
	await close()

# ---- the railway -------------------------------------------------------

## Shots while a train is out: it arrives where the points send it, and throws them behind it.
func ride() -> void:
	var r := room as RailwayPuzzle
	var points := r.points_now()
	var goes := RailwayPuzzle.route(points)
	put(Vector3(0.5, 0.05, -2.0))
	(room.piece("Send") as KeyPiece).press()
	await wait(0.3)
	if not check(r.busy and r.sent.size() == 1, "no train leaves"):
		return
	var e := hunter("spitter", Vector3(0, 0.1, 4.0))
	check(await until(func() -> bool: return up(), 6.0), "during a ride: hunted, and the weapon stays down")
	check(r.busy, "the ride is over before there was anything to shoot at")
	var had := rounds()
	# Once at the train itself, and then at what hunts
	look(r.car(r.sent[0][0], 0).global_position)
	await get_tree().physics_frame
	await click()
	check(rounds() < had, "during a ride one cannot fire")
	check(await kill(e), "during a ride it cannot be killed")
	check(await until(func() -> bool: return not r.busy, 15.0), "the train does not arrive")
	check(r.sent.size() == 1 and r.sent[0][1] == goes[0], "the train is at %s, and the points sent it to %d" % [r.sent, goes[0]])
	check(r.points_now() == goes[1] and [r.at("Points_0"), r.at("Points_1"), r.at("Points_2")] == goes[1], "the points are %s %s, and should be %s" % [r.points_now(), [r.at("Points_0"), r.at("Points_1"), r.at("Points_2")], goes[1]])
	await wait(6.0)

## Something stands in the door: with the weapon up it can be moved out of the way, and its body is in nobody's.
func doorway() -> void:
	put(Vector3(0, 0.05, -1.6))
	look(Vector3(0, 1.6, 5.0))
	var e := hunter("spitter", Vector3(0, 0.1, 0.15))
	e.run_speed = 0.0
	e.walk_speed = 0.0
	key(KEY_W, true)
	await wait(1.5)
	key(KEY_W, false)
	print("      railway: one that stands in the door stops the player at z %.2f" % player.global_position.z)
	check(up(), "something stands in the door, and the weapon stays down")
	put(Vector3(0, 0.05, -3.0))
	check(await kill(e), "what stands in the door cannot be killed")
	await wait(1.0)
	put(Vector3(0, 0.05, -1.6))
	look(Vector3(0, 1.6, 5.0))
	key(KEY_W, true)
	check(await until(func() -> bool: return player.global_position.z > 1.0, 4.0), "with it dead the way out is still blocked at %.2f" % player.global_position.z)
	key(KEY_W, false)
	put(Vector3(0, 0.05, -2.0))
	await wait(5.0)

func run() -> Array[String]:
	Settings.volatile = true
	var old := SaveFile.path
	SaveFile.path = "user://test_quiet_rooms.json"
	SaveFile.erase()
	var some := OS.get_environment("ROOMS")
	for which: String in some.split(",") if some else ROOMS:
		await hunted(which)
	Game.reached = []
	Game.level_states = {}
	Game.flags = {warden_truce = false, revealed = false}
	SaveFile.erase()
	SaveFile.path = old
	return bad
