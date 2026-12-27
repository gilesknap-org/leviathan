extends Node
# What was found by reading the game for two once more: one press holds one handle, and one person has one hand on a gate; the
# partner is known to come back to a place. Two real machines: levels/l2_workings/test/pair_again.gd and coop/tests/pair_begins.gd.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array[String]:
	await _one_press()
	await _their_zones()
	return bad

# ---- a gate for two ----------------------------------------------------

class Stage extends CoopStage:
	var real := Player.new()
	func _spawn_player() -> void:
		real.name = "Player"
		real.set_meta(&"coop_slot", 0)
		real.position = Vector3(0, 0, 1.5)
		add_child(real)
		player = real
		b = _one("Moss", 1)

func _key(on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.keycode = KEY_E
	e.pressed = on
	Input.parse_input_event(e)

func _face(p: Player, at: Vector3) -> void:
	var to := at - p.view.aim_origin()
	p.view.set_facing(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func _one_press() -> void:
	var s := Stage.new()
	s.starts = [Vector3.ZERO, Vector3(0, 0, 8)]
	s.slab(Vector3(-20, -1, -20), Vector3(20, 0, 20))
	var gate := TwoHander.new()
	gate.width = 1.6
	s.add_child(gate)
	get_tree().root.add_child(s)
	get_tree().current_scene = s
	await s.ticks(20)
	var me := s.real
	var left := gate.handles[0]
	var right := gate.handles[1]
	_face(me, left.use_point())
	await s.ticks(10)
	_key(true)
	check(await s.until(func() -> bool: return left.holder == me, 1.0), "a handle is not held")
	_face(me, right.use_point())
	await s.ticks(90)
	check(me.interact.target == right, "the other handle is not in view")
	check(left.holder == me and right.holder == null and not gate.is_open, "one press holds two handles, and one alone has the gate of two open")
	_key(false)
	await s.ticks(5)
	_key(true)
	check(await s.until(func() -> bool: return right.holder == me, 1.0) and left.holder == null, "a new press does not hold the other handle")
	_key(false)
	await s.ticks(5)
	# Whatever their machine says
	for id: String in ["Handle0", "Handle1"]:
		gate._hear(&"grip", 1, [id, true, Vector2.ZERO])
	await s.ticks(90)
	check(not gate.is_open and gate.hands("Handle0") == 0 and gate.hands("Handle1") == 1, "one pulls at both handles")
	gate._hear(&"grip", 0, ["Handle0", true, Vector2.ZERO])
	check(await s.until(func() -> bool: return gate.is_open, 3.0), "two do not get it open")
	s.queue_free()
	await get_tree().process_frame

# ---- where the partner is ----------------------------------------------

func _their_zones() -> void:
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.level_states = {}
	var arena: Level = load("res://tests/arena.tscn").instantiate()
	add_child(arena)
	for i in 3:
		await get_tree().physics_frame
	var player := arena.player
	player.invulnerable = true
	player.global_position = Vector3(12, 0.1, -12)
	for i in 5:
		await get_tree().physics_frame
	var told := []
	arena.zone_entered.connect(func(z: Zone, first: bool) -> void: told.append([String(z.name), first]))
	for i in 2:
		var z := Zone.new()
		z.name = "Z%d" % i
		z.position = Vector3(-6 + i * 5.5, 1, 14)
		z.size = Vector3(6, 4, 6)
		z.objective = "Place %d" % i
		arena.add_child(z)
	var them := CoopPartner.new()
	them.position = Vector3(-6, 0.1, 13)
	arena.add_child(them)
	var go := func(x: float) -> void:
		them.global_position.x = x
		for i in 5:
			await get_tree().physics_frame
	await go.call(-6.0)
	check(told == [["Z0", true]], "the partner's first place: %s" % [told])
	await go.call(-3.2)
	await go.call(0.5)
	check(told.slice(1) == [["Z1", true]], "their second: %s" % [told])
	Game.set_objective("Something else")
	await go.call(-3.2)
	await go.call(-6.0)
	check(told.slice(2) == [["Z0", false]], "nobody hears that the partner is back: %s" % [told])
	check(Game.objective == "Something else", "a place says once what to do")
	# Half over the edge and back
	await go.call(-3.2)
	await go.call(-6.0)
	check(told.slice(3) == [["Z1", false], ["Z0", false]], "over the edge and back: %s" % [told])
	arena.queue_free()
	await get_tree().process_frame
