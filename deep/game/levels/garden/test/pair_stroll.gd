extends "res://levels/l4_fever/test/pair_descent.gd"
# Two games take the Garden together, from the first sight to the thin wall, with keys and mouse only: the light, the water, the
# duet, the strider, the last glade.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/garden/test/pair_stroll.gd delay=40 loss=2 most=1500 rooms=stroll
#     [+calm][+swap][+seed3][+tries9][+to9][+trace]   the words of pair_descent.gd

const STROLL := [
	["the edge", "until", Vector3(0, 0, -14), "", &"garden_seen"],
	["the lip", "go", Vector3(-3, 0.6, -44), ""],
	["the light", "do", Vector3.INF, "_lead_the_light"],
	["the water", "do", Vector3.INF, "_press_the_cushions"],
	["the song", "do", Vector3(-33, -6, -74), "_sing_it"],
	["the ring", "do", Vector3(0, -6, -99), "_through_the_ring"],
	["the near shelf", "go", Vector3(0, -4, -132), ""],
	["over the hollow", "do", Vector3(0, -4, -221), "_on_its_back"],
	["the picnic", "go", Vector3(-7, -4, -246), ""],
	["before the glade", "go", Vector3(4, -4.9, -268), ""],
	["the last glade", "until", Vector3(2, -5, -287), "", &"garden_open"],
	["the thin wall", "do", Vector3(2, -5, -314), "_way_out"],
]
## Nobody comes back from a death with less health, whatever the difficulty.
const LEAST := 50.0
const SAVES := {Arrived = 0, Lip = 2, CutSave = 2, NearShelf = 7, FarShelf = 8, Picnic = 9, BeforeLast = 10}

func _chapter() -> StringName:
	return &"garden"

func _route() -> Array:
	return STROLL

func _pick_up() -> Dictionary:
	return SAVES

func _healed(flag: StringName, longest: float) -> void:
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(flag)), longest), "%s, by hand" % flag):
		stuck += 1

## One flower each.
func _lead_the_light(_s: Array) -> void:
	var m := _level.get("mending") as GardenMending
	if Game.flag(&"garden_light"):
		return
	var dish := m.first if _my_turn() else m.second
	var right := 1 if _my_turn() else 2
	await _walk(dish.global_position, String(dish.name), 1.9)
	_hands(false)
	for i in 6:
		if dish.value == right or Game.flag(&"garden_light"):
			break
		var was := dish.value
		_good(await _press(dish.use_point(), func() -> bool: return dish.value != was, 0.0), "%s turns by hand" % dish.name)
		await _secs(1.2)
	await _healed(&"garden_light", 20.0)
	_hands(true)

## One cushion each.
func _press_the_cushions(_s: Array) -> void:
	if Game.flag(&"garden_water"):
		return
	var m := _level.get("mending") as GardenMending
	await _walk(m.pads[0 if _my_turn() else 1].global_position, "a cushion", 0.5)
	_hands(false)
	await _healed(&"garden_water", 40.0)
	_hands(true)

func _sing_it(s: Array) -> void:
	if Game.flag(&"puzzle_duet"):
		return
	await _walk(s[2], s[0], 1.2)
	var room := _find("Puzzle_duet") as PuzzleRoom
	if not _good(await _until(func() -> bool: return room.built() and room.get_child(0) is DuetPuzzle, 20.0), "the room is there"):
		stuck += 1
		return
	var p := room.get_child(0) as DuetPuzzle
	var side := 0 if _my_turn() else 1
	var hands := Fingers.new()
	add_child(hands)
	hands.setup(_player, p, false)
	await _meet("at its door")
	if side == 1:
		await _ticks_until(func() -> bool: return _noted("in with the flowers"), 40.0)
	_hands(false)
	var trouble: Array[String] = []
	var stand := DuetPuzzle.STAND + DuetPuzzle.side_way(side)
	for at: Vector3 in [Vector3(0, 0, 1.0), Vector3(0, 0, -2.5), stand]:
		if not await hands.walk(room.to_global(at)):
			trouble.append("cannot walk to %s, at %s" % [at, room.to_local(_player.global_position).snappedf(0.1)])
	_note("in with the flowers")
	var played := 0
	var from := clock
	while not p.is_solved and clock - from < 260.0:
		var asked := p._asked and not p.singing and p.in_two() and not p._voices.has(side)
		var mine := p.rest().filter(func(n: StringName) -> bool: return DuetPuzzle.side_of(n) == side) if asked else []
		if mine.is_empty():
			_bot._key("use", false)
			await _tick()
			continue
		var flower := p._flowers[mine[0]] as KeyPiece
		var heard := [false]
		var hear := func(_k: KeyPiece) -> void: heard[0] = true
		flower.pressed.connect(hear)
		if await _press(flower.use_point(), func() -> bool: return heard[0], 0.0):
			played += 1
		else:
			trouble.append("%s does not answer" % mine[0])
		flower.pressed.disconnect(hear)
		await _secs(0.3)
	_say("   %d flowers played by this one, %d words" % [played, p.turn])
	await _healed(&"puzzle_duet", 20.0)
	await _secs(4.0)
	if side == 1:
		await _ticks_until(func() -> bool: return _noted("out of the flowers"), 40.0)
	for at: Vector3 in [Vector3(0, 0, -2.5), Vector3(0, 0, 1.0), Vector3(0, 0, 3.0)]:
		if not await hands.walk(room.to_global(at)):
			trouble.append("cannot walk out by %s, at %s" % [at, room.to_local(_player.global_position).snappedf(0.1)])
	_note("out of the flowers")
	_good(trouble.is_empty(), "nothing went wrong in there: %s" % [trouble])
	hands.queue_free()
	_hands(true)

func _through_the_ring(s: Array) -> void:
	var gate := _find("Gate") as FeverValve
	await _walk(s[2], s[0], 1.6)
	if not _good(await _ticks_until(gate.passable, 30.0), "the ring opens"):
		stuck += 1

## Straight there on the keys. False if it took too long.
func _straight_on(to: Callable, within: float, longest: float) -> bool:
	_hands(false)
	var time := 0.0
	var gap := func() -> float: return (((to.call() as Vector3) - _player.global_position) * Vector3(1, 0, 1)).length()
	while time < longest and gap.call() > within:
		var at: Vector3 = to.call()
		_look(Vector3(at.x, _player.view.aim_origin().y, at.z))
		_bot._key("forward", time > 0.4)
		await _tick()
		time += 1.0 / 60.0
	_bot._key("forward", false)
	return gap.call() <= within

func _on_its_back(s: Array) -> void:
	var st := _level.get("strider") as GardenStrider
	for attempt in 3:
		await _walk(Vector3(1.0 if _my_turn() else -1.0, -4, -134), "the near shelf", 1.2)
		if not _good(await _ticks_until(func() -> bool: return st.along < 1.0 and not st.moving, 120.0), "the strider is here: %.1f" % st.along):
			break
		await _straight_on(func() -> Vector3: return st.to_global(Vector3(0.7 if _my_turn() else -0.7, 0, 0.4)), 0.4, 12.0)
		_say("   on its back: %s, %s from its middle" % [st.carries(_player), st.to_local(_player.global_position).snappedf(0.1)])
		var off := [0]
		var there := await _ticks_until(func() -> bool:
			off[0] += int(not st.carries(_player))
			return st.along > st.length() - 0.5 and not st.moving or off[0] > 300, 150.0)
		_say("   off its back for %d ticks, %.1f m of %.1f, the other one %s" % [off[0], st.along, st.length(), "aboard" if st.carries(_pal()) else "not aboard"])
		if there and off[0] <= 300:
			_good(off[0] < 60, "it carries whoever is here over the hollow")
			if await _straight_on(func() -> Vector3: return s[2], 1.0, 12.0):
				_hands(true)
				return
		_say("   once more, from %s" % _here())
	_hands(true)
	_carry(s[2], s[0])
