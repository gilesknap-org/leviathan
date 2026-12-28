extends Node
# Her word cards for two (puzzles/cards/ink_lamp.gd), stepped by hand: the ink shows only while somebody holds the switch, and
# behind the sheet; nobody reaches through it; whoever is left alone has the puzzle of one player; and one player's is as it was.

const STEP := 1.0 / 60.0
var bad: Array[String] = []

func run() -> Array[String]:
	_want(_open(false).lamp == null, "one player has the lamp")
	await _two()
	CardsPuzzle.for_two = false
	Game.set_flag(&"puzzle_cards", false)
	return bad

func _open(two: bool) -> CardsPuzzle:
	CardsPuzzle.for_two = two
	var room := load("res://puzzles/cards/cards.tscn").instantiate() as CardsPuzzle
	add_child(room)
	if not two:
		var places := {}
		for i in 5:
			places[CardsPuzzle.LINE[i]] = room.pegs.places[i].origin.snappedf(0.01)
		_want(is_equal_approx(places[&"here"].z, -1.32) and is_equal_approx(places[&"please"].z, -4.68), "one player's strips hang elsewhere: %s" % places)
		room.queue_free()
	return room

func _want(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func _two() -> void:
	var room := _open(true)
	await get_tree().process_frame
	var lamp := room.lamp
	lamp.set_physics_process(false)
	var step := func(seconds: float) -> void:
		for i in maxi(int(seconds / STEP), 1):
			lamp.run(STEP)
			lamp.follow(STEP)
	var strip := room.strip(&"hello")
	var ink := lamp._inks[CardsPuzzle.LINE.find(&"hello")]
	step.call(1.0)
	_want(not lamp.lit and not lamp.shows(strip) and ink.get_shader_parameter(&"lit") == 0.0, "the ink shows with nobody at the switch")
	lamp._hear(&"grip", 0, ["Lamp", true, Vector2.ZERO])
	step.call(1.0)
	_want(lamp.lit and CardsPuzzle.LINE.all(func(w: StringName) -> bool: return lamp.shows(room.strip(w))) and ink.get_shader_parameter(&"lit") == 1.0, "not every strip shows on the string under the lamp")
	_want(room._hint_branch() == "_d", "Tully speaks as to one player")
	strip.try_value(5)
	for i in 60:
		await get_tree().process_frame
	step.call(STEP)
	_want(not lamp.shows(strip) and ink.get_shader_parameter(&"lit") == 0.0, "a strip can be read under its card")
	# Hands: not through the sheet, but round either end of it
	var there := Vector3(-3.84, 1.5, -2.6)
	_want(lamp.between(Vector3(-1.9, 1.64, -2.6), there), "one reaches through the sheet")
	_want(not lamp.between(Vector3(-3.0, 1.64, -2.6), there) and not lamp.between(Vector3(-2.0, 1.64, -0.5), Vector3(-3.84, 1.5, -1.0)), "the sheet is in the way where there is none")
	lamp._hear(&"grip", 0, ["Lamp", false, Vector2.ZERO])
	step.call(1.0)
	_want(not lamp.lit, "it burns on when it is let go")
	# Left alone
	CardsPuzzle.for_two = false
	step.call(CoopTale.ALONE - 1.0)
	_want(not lamp.one, "it did not wait for the other")
	step.call(3.0)
	_want(lamp.one and lamp.shows(strip) and ink.get_shader_parameter(&"plain") == 1.0 and lamp._wall.disabled, "whoever is left alone cannot read them")
	_want(room._hint_branch() == "", "and is spoken to as two")
	CardsPuzzle.for_two = true
	step.call(1.0)
	_want(not lamp.one, "with the other back it is not for two again")
	# Saved by one player, half done, and carried on by two; and the answer
	var save: Dictionary = {solved = false, hints = 1, places = {Strip_hello = 6, Strip_here = 0, Strip_go = 1, Strip_please = 4, Strip_thank_you = 3}}
	room.load_state(save)
	_want(strip.value == 6 and not room.is_solved, "a save of one player's does not load")
	room.load_state({solved = true, hints = 1, places = {}})
	step.call(2.0)
	_want(room.is_solved and lamp.one, "solved, the sheet still hangs")
	room.queue_free()
