extends "res://levels/l4_fever/test/pair_descent.gd"
# Two games take the Engine together, from the balcony to the rope, with keys and mouse only: three feeds, the Brood Mother, the
# bore in turns, the strokes, the words, the way out.
#   run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l5_engine/test/pair_ascent.gd delay=40 loss=2 most=1800 rooms=up
#     [+calm][+swap][+seed3][+tries9][+to9][+trace]   the words of pair_descent.gd

const EngineWalk := preload("res://levels/l5_engine/test/walk_stage.gd")
const CAREFUL := preload("res://levels/l5_engine/test/careful_bot.gd")
const Hands := preload("res://levels/l5_engine/test/hands.gd")
const BY_THEMSELVES := {"!updraught": "_ride_the_draught", "!brood": "_kill_her", "!wound": "_at_her_wound", "!escape": "_run_for_it", "!aboard": "_take_the_rope"}

## The legs of the one-player walk, by hand alone, at this one's pace: they wait while somebody is down, and help.
class Legs extends EngineWalk:
	var pair: Node
	var _spot := Vector3.INF
	var _idle := 0.0

	func _tick() -> void:
		await pair._tick()
		clock = pair.clock
		_idle += 1.0 / 60.0
		if is_instance_valid(bot._target) or ((player.global_position - _spot) * Vector3(1, 0, 1)).length() > 2.0:
			_spot = player.global_position
			_idle = 0.0
		# How far she is, the guest's game does not know: only what there is to see of it
		if Coop.guest and is_instance_valid(Game.boss) and Game.boss is Brood:
			var her := Game.boss as Brood
			her.phase = 1 + her.phase_marks.filter(func(mark: float) -> bool: return her.health <= her.max_health * mark + 1.0).size()
		_hop()
		_push()
		_count()
		# Doors that open give ways that are none for the walker's map
		if Engine.get_physics_frames() % 60 == 0:
			CarefulBot.only_real_ways(level)

	## Something near hunts them, but nobody has come into view for a while: a person goes on.
	func _pressed() -> bool:
		return _idle < 15.0 and super()

	func at(phase: String) -> void:
		pair._say("%s at %s" % [phase, player.global_position.snapped(Vector3.ONE * 0.1)])

var _legs: Legs

func _chapter() -> StringName:
	# Whoever falls has a long way back
	longest_wait = 480000
	return &"l5_engine"

## The steps of the one-player walk.
func _route() -> Array:
	return EngineWalk.STEPS.map(func(s: Array) -> Array:
		return [s[0].trim_prefix("!"), "do", s[1], BY_THEMSELVES[s[0]]] if s[0] in BY_THEMSELVES else [s[0], "leg", s[1], s[2], s[3]])

func _what_they_bring() -> void:
	super()
	for i in first_step:
		if EngineWalk.STEPS[i][3]:
			Game.flags[StringName(EngineWalk.STEPS[i][3])] = true

func _take_over() -> void:
	super()
	(_bot as CarefulBot).far = true
	CAREFUL.only_real_ways(_level)
	if is_instance_valid(_legs):
		_legs.free()
	_legs = Legs.new()
	_legs.pair = self
	_legs.calm = calm
	_legs.level = _level
	_legs.player = _player
	_legs.bot = _bot
	_legs._usual = _bot._p
	_legs.fight = _level.get_node(^"Play/BroodFight")
	add_child(_legs)
	if host and Game.checkpoint_id:
		reached[Game.checkpoint_id] = _on_from(Game.checkpoint_id.get_file())

func _make_bot() -> Bot:
	return CAREFUL.new()

## The feeds may be shut in any order, and the same places save again after each: after the last that is done.
func _on_from(save: String) -> int:
	var next := 0
	for i in EngineWalk.STEPS.size():
		var s: Array = EngineWalk.STEPS[i]
		if s[3] and Game.flag(s[3]) or s[0] == EngineWalk.PICK_UP.get(save, "") and Game.flag(&"l5_feed_3") and (save != "RingEdge" or Game.flag(&"l5_feed_2")):
			next = maxi(next, i + int(s[3] != ""))
	return maxi(next, 11) if save == "ControlSafe" and Game.flag(&"l5_feed_1") and not Game.flag(&"l5_feed_3") else next

func _step(s: Array) -> void:
	if s[1] != "leg":
		await super(s)
		return
	await _leg(s[0], s[2])
	if s[3] and not Game.flag(s[4]):
		var thing: Node3D = _level.get_node("Play/" + s[3])
		if _my_turn():
			_good(await _legs._press(thing, func() -> bool: return bool(Game.flag(s[4])), 20.0), "%s by hand" % s[3])
	if s[4]:
		_hands(true)
		if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(s[4])) and not Story.in_cutscene, 60.0), "%s for both" % s[4]):
			stuck += 1

func _leg(title: String, to: Vector3) -> void:
	_hands(true)
	_bot.active = true
	_legs._blocked = false
	for i in 3:
		await _legs._step([title, to, "", ""])
		# There, and over the edge the moment after: up again
		if _legs._blocked or _legs.fight.running or _player.global_position.distance_to(to) <= 4.0:
			break
	if _legs._blocked or _player.global_position.distance_to(to) > 4.0 and not _legs.fight.running:
		_carry(to, title)
	_bot.goal = Vector3.INF

## Their own hands hold the keys down, not the bot's.
func _help_up() -> void:
	for a: StringName in [&"move_forward", &"sprint", &"jump", &"interact"]:
		Input.action_release(a)
	var was := _bot.active
	_bot.active = true
	await super()
	_bot.active = was

func _go_by_hand(points: Array, limit := 12.0) -> bool:
	_bot.active = false
	_bot.release_all()
	var made: int = await Hands.run(_legs._tick, _player, points, false, false, limit)
	_bot.active = true
	return made == points.size()

func _ride_the_draught(s: Array) -> void:
	_hands(true)
	for i in 3:
		await _legs._updraught()
		if _player.global_position.y > 30.0:
			break
	await _leg(s[0], s[2])

func _kill_her(_s: Array) -> void:
	_hands(true)
	if not Game.flag(&"l5_brood_dead"):
		await _legs._brood()
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_brood_dead")), 10.0), "she is dead"):
		stuck += 1

# ---- at the wound ------------------------------------------------------

func _at_her_wound(_s: Array) -> void:
	if Game.flag(&"l5_answered"):
		return
	if not Game.flag(&"l5_last_word"):
		await _leg("the wound", Vector3(12.6, 17, 7.3))
		await _pull_it()
		await _strike_it()
	await _say_it()
	_hands(true)
	_bot.active = true

func _pull_it() -> void:
	var p: PairPull = _level.get("pair_pull")
	if not _good(await _until(func() -> bool: return p.wanted and not Story.in_cutscene, 90.0), "it is time to pull"):
		stuck += 1
		return
	var me := Coop.number(_player)
	var grip := p._ends[me]
	var side := EngineBoreAxis.UP.cross(Vector3.UP).normalized() * (0.5 if me else -0.5)
	_good(await _go_by_hand([Vector3(12.9, 17.05, 7.45) + side]), "up to the bore: %s" % _here())
	_hands(false)
	var rest := false
	var from := clock
	var let_go := 0
	while p.wanted and clock - from < 180.0:
		# In turns, one always on it; where it bites both hang on for as long as their arms last
		if p.slipped[me] or p.tired[me] > (0.92 if p.at_catch() else 0.66):
			let_go += int(not rest)
			rest = true
		elif p.tired[me] < 0.2:
			rest = false
		var other_holds := p.pulls(1 - me)
		var on := not rest and (p.at_catch() or is_instance_valid(grip.holder) or not other_holds and (_my_turn() or clock - from > 3.0) or p.tired[1 - me] > 0.45)
		_look(grip.use_point())
		_bot._key("use", on and (grip.holder == _player or _player.interact.target == grip))
		await _tick()
	_bot._key("use", false)
	_say("   out in %.0f s, this one rested %d times" % [clock - from, let_go])
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_pulled")), 5.0), "it is out: %.2f, %s" % [p.pull.done, _button(grip)]):
		stuck += 1

func _strike_it() -> void:
	var r: EngineRhythm = _level.get("rhythm")
	if not _good(await _until(func() -> bool: return r.active and not Story.in_cutscene, 90.0), "the collar waits"):
		stuck += 1
		return
	# Whether this one struck last
	var last := int(not _my_turn())
	var before := 0.0
	var mine := -9.0
	var struck := 0
	var from := clock
	_bot.active = false
	_bot.release_all()
	_hands(false)
	while r.active and clock - from < 120.0:
		_look(r._touch.use_point())
		var there := _player.interact.target == r._touch
		_bot._key("forward", not there and _player.global_position.distance_to(r._touch.global_position) > 1.6)
		if r.clock < before - 1.0:
			last = int(clock - mine < 0.8)
		before = r.clock
		var due := r.count == 0 or r.clock > 8.7
		if there and due and (last == 0 or r.count == EngineRhythm.STROKES - 1) and clock - mine > 1.6:
			mine = clock
			struck += 1
			_bot._key("use", true)
			for i in 4:
				await _tick()
			_bot._key("use", false)
		await _tick()
	_bot._key("forward", false)
	if not _good(r.count >= EngineRhythm.STROKES, "three strokes, nine seconds apart, %d of them by this one: %d" % [struck, r.count]):
		stuck += 1

func _say_it() -> void:
	var words: EngineWords = _level.get("words")
	var chime := words.chime
	var me := Coop.number(_player)
	if not _good(await _until(func() -> bool: return words.at >= 0 and chime.enabled, 60.0), "the cards are lit"):
		stuck += 1
		return
	_good(await _go_by_hand([chime.to_global(Vector3(0.4 if _my_turn() else -0.4, 0.1, 1.5))]), "before the irons: %s" % _here())
	_bot.active = false
	_hands(false)
	var from := clock
	var rung := 0
	while words.at >= 0 and clock - from < 200.0:
		var turn := words._by != me if words._by >= 0 else (words.at % 2 == 0) == _my_turn()
		# After the last note it takes a moment until the host has heard it
		if words.busy or not turn or Phrases.progress(words._run, words.ORDER[words.at]) >= Phrases.notes(words.ORDER[words.at]).size():
			await _tick()
			continue
		var note := words._next()
		var lug := chime._bars[EngineVoice.NOTES.find(note)] as EngineLug
		var had := words._run.size()
		if await _ring(chime, lug, func() -> bool: return words.busy or words._run.size() != had or words._by == me):
			rung += 1
		else:
			_say("   %s does not ring from %s, in view %s" % [note, _here(), _player.interact.target])
		await _secs(0.4)
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_answered")), 60.0), "all four words, %d notes by this one: at %d, %s" % [rung, words.at, words._run]):
		stuck += 1

## The irons hang close together: not before the eye rests on the right one.
func _ring(chime: EngineChime, lug: EngineLug, done: Callable) -> bool:
	var at := lug.touch.use_point()
	var rests := 0
	for i in 360:
		if done.call():
			_bot._key("use", false)
			return true
		_look(at)
		var off := (at - _player.view.aim_origin()).angle_to(_player.view.forward())
		rests = rests + 1 if off < 0.02 and chime.aimed(_player) == lug.step and _player.interact.target == lug.touch else 0
		_bot._key("use", rests > 3 and rests % 40 < 8)
		await _tick()
	_bot._key("use", false)
	return false

# ---- the way out -------------------------------------------------------

func _run_for_it(_s: Array) -> void:
	_hands(true)
	_bot.active = true
	(_bot as CarefulBot).careful = false
	_legs._blocked = false
	if not Game.flag(&"l5_out"):
		await _legs._escape()
	if not _good(await _ticks_until(func() -> bool: return bool(Game.flag(&"l5_out")), 90.0), "both are up and out: %s, the other one at %s" % [_here(), _pal().global_position.snappedf(0.1)]):
		stuck += 1

func _take_the_rope(_s: Array) -> void:
	_hands(true)
	_bot.active = true
	await _walk(Vector3(-107, 157, -174), "the rope", 2.4)
	await _meet("at the rope")
	var rope: Interactable = _level.get_node(^"Play/RopeUse")
	if _my_turn():
		_good(await _legs._press(rope, func() -> bool: return rope.spent or Story.in_cutscene, 15.0), "one takes the rope: '%s'" % _player.interact._text)
	if not _good(await _until(func() -> bool: return _finished(), 240.0), "it is over"):
		stuck += 1

## There is nothing after it.
func _the_end() -> void:
	_note("seen it end")
	await _until(func() -> bool: return _noted("seen it end"), 30.0)
