class_name PairPull extends CoopPiece
# The bore for two. There is a grip on either side of the clamp, and arms tire: whoever pulls has to let go and rest before they
# slip, and while nobody pulls it slides back to where it last bit. So they pull in turns. Where it bites again it takes both at
# once. Whoever is left alone for a while pulls it out as one player does (EnginePull), and that is where it is kept.

const TIRES := 3.6
const RESTS := 1.9
## Shares of the way in a second, for one pair of arms and for two.
const ONE := 0.052
const BOTH := 0.105
const BITES := 1.2
const REACH := 0.9
const GRIPS: Array[String] = ["Grip0", "Grip1"]

var pull: EnginePull
## The level's word that it is time.
var wanted := false
var one := false
## Of each player, by slot: how tired, and whether their hands have slipped and not been rested yet.
var tired: Array[float] = [0.0, 0.0]
var slipped: Array[bool] = [false, false]
var _bite := 0.0
var _alone := 0.0
var _began := false
var _heard := 0
var _jerks := 0
var _shown := 0.0
var _ends: Array[Handle] = []
var _groan: Node

func _ready() -> void:
	super()
	for i in 2:
		var h := Handle.new()
		h.name = GRIPS[i]
		h.verb = "to pull the bore"
		h.extra_reach = REACH
		h.enabled = false
		add_child(h)
		h.position = _place(i)
		_ends.append(h)

## The grips go up with the clamp, as far as it has come.
func _place(i: int) -> Vector3:
	return EngineBoreAxis.UP.cross(Vector3.UP).normalized() * (0.62 if i else -0.62) + EngineBoreAxis.UP * _shown * EnginePull.SLIDE

func state() -> Variant:
	return [wanted, one, snappedf(pull.done, 0.002), snappedf(tired[0], 0.05), snappedf(tired[1], 0.05), slipped[0], slipped[1], _jerks]

func take(value: Variant, now: bool) -> void:
	if not value is Array or value.size() != 8:
		return
	wanted = value[0]
	one = value[1]
	pull.done = value[2]
	tired = [value[3], value[4]]
	slipped = [value[5], value[6]]
	_jerks = value[7]
	if now:
		_shown = pull.done
		_heard = _jerks

## A restart comes back to before it was pulled.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func in_two() -> bool:
	return wanted and not one

## Whether this one's hands do anything.
func pulls(slot: int) -> bool:
	return not slipped[slot] and GRIPS.any(func(grip: String) -> bool: return _held.get(grip, {}).has(slot))

func at_catch() -> bool:
	return EnginePull.CATCHES.any(func(c: float) -> bool: return absf(pull.done - c) < 0.012)

func run(delta: float) -> void:
	_alone = 0.0 if Coop.together() or Game.is_busy() else _alone + delta
	one = not Coop.together() and (one or _alone >= CoopTale.ALONE)
	pull.enabled = wanted and one
	if not in_two() or Story.in_cutscene:
		return
	var at_it := 0
	for slot in 2:
		var on := GRIPS.any(func(grip: String) -> bool: return _held.get(grip, {}).has(slot))
		if on and not slipped[slot]:
			at_it += 1
			tired[slot] = minf(tired[slot] + delta / TIRES, 1.0)
			slipped[slot] = tired[slot] >= 1.0
		elif not on:
			tired[slot] = maxf(tired[slot] - delta / RESTS, 0.0)
			slipped[slot] = slipped[slot] and tired[slot] > 0.35
	if at_it and not _began:
		_began = true
		pull.started.emit()
	if at_it == 0:
		_bite = 0.0
		pull.done = move_toward(pull.done, pull.floor_of(), delta * 0.16)
	elif at_catch():
		# It has bitten. One holds it there and no more
		_bite = _bite + delta if at_it == 2 else 0.0
		if _bite >= BITES:
			_bite = 0.0
			_jerks += 1
			pull.done += 0.03
	else:
		var before := pull.done
		pull.done = minf(before + (BOTH if at_it == 2 else ONE) * delta, 1.0)
		for c in EnginePull.CATCHES:
			if before < c and pull.done >= c:
				pull.done = c                     # not past it by a long step
	if pull.done >= 1.0:
		wanted = false
		pull.free.emit()

func follow(delta: float) -> void:
	var on := in_two() and not Story.in_cutscene
	var me := 1 if Coop.guest else 0
	var mine := false
	for h in _ends:
		h.enabled = on
		mine = mine or is_instance_valid(h.holder)
		h.waiting = "Let go and rest your hands" if slipped[me] or tired[me] > 0.72 else "Pull at the same time" if at_catch() else ""
	if not wanted:
		return
	_shown = lerpf(_shown, pull.done, 1.0 - exp(-14.0 * delta))
	if Coop.guest or on:
		pull.show_at(_shown)
	for i in 2:
		_ends[i].position = _place(i)
		# Whoever stands where they began still has it in their hands
		_ends[i].extra_reach = REACH + _shown * EnginePull.SLIDE
	if _jerks != _heard:
		_heard = _jerks
		Sfx.play(&"spanner_hit_metal", global_position, 2.0, 0.55)
		Fx.burst(&"sparks", global_position, Vector3.UP, 1.4)
		Fx.shake(0.45)
	if on and mine:
		# What the other one pulls is felt too
		Settings.rumble(0.2 + 0.3 * tired[me], 0.35 + 0.4 * tired[1 - me], 0.08)
	if on and (tired[0] > 0.1 or tired[1] > 0.1) and not is_instance_valid(_groan):
		_groan = Sfx.play(&"metal_groan", global_position, 1.0, 0.7 + pull.done * 0.25)
