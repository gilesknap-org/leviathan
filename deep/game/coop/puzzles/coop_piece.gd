class_name CoopPiece extends Node3D
# Base of everything two players share. One plain value is the whole truth; the host changes it, everyone shows it.
#   state() -> Variant            the truth, plain values only
#   take(value, now)              adopt it; `now` means without easing (a load, or joining late)
#   act(action, slot, arg)        host only: a player did something
#   run(delta)                    host only, each physics tick
#   follow(delta)                 everywhere, each physics tick, after run: move bodies, lights and sounds to match
# Players' machines call ask(), never act(). `Coop` carries it all; with one machine it is all just here.
# Bodies are only ever placed by the host: Coop copies every moving body to the guest, with whoever stands on it.

## Told whenever the host changes something worth hearing about.
signal changed

const RATE := 0.05

var _wait := 0.0
var _last: Variant
var _quiet := 0
var _fresh := true

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"coop_piece")

func state() -> Variant:
	return null

func take(_value: Variant, _now: bool) -> void:
	pass

func act(_action: StringName, _slot: int, _arg: Variant) -> void:
	pass

func run(_delta: float) -> void:
	pass

func follow(_delta: float) -> void:
	pass

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return state()

func load_state(value: Variant) -> void:
	take(value, true)

## The guest hears of changes from _share(), oftener than from the sweep of saved things.
func show_state(_value: Variant) -> void:
	pass

## Host: which of our Handles are being held: name -> {slot: stick}.
var _held := {}

## Host: how many hands are on a handle of ours.
func hands(handle: String) -> int:
	return _held.get(handle, {}).size()

## Host: the slot of somebody holding it, or -1.
func held_by(handle: String) -> int:
	for slot: int in _held.get(handle, {}):
		return slot
	return -1

func stick_of(handle: String) -> Vector2:
	for slot: int in _held.get(handle, {}):
		return _held[handle][slot]
	return Vector2.ZERO

func _grip(slot: int, arg: Array) -> void:
	if not _held.has(arg[0]):
		_held[arg[0]] = {}
	if arg[1]:
		# Also when the guest says so
		var handle := find_child(arg[0], true, false) as Handle
		if handle and not handle.ready_to_use():
			return
		# Nobody holds two, whatever their machine says: what takes two hands takes two people
		for other: String in _held:
			if other != arg[0]:
				_held[other].erase(slot)
		_held[arg[0]][slot] = arg[2]
	else:
		_held[arg[0]].erase(slot)

func _drop_lost() -> void:
	for handle: String in _held:
		for slot: int in _held[handle].keys():
			if not Pair.is_up(Pair.by_slot(slot)):
				_held[handle].erase(slot)

func ask(action: StringName, slot: int, arg: Variant = null) -> void:
	if Coop.guest:
		Coop.ask(self, action, arg)
	else:
		_hear(action, slot, arg)

func coop_asked(player: Player, what: StringName, value: Variant) -> void:
	_hear(what, Pair.slot_of(player), value)

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"now" and Coop.guest:
		Coop.world.begin_showing()
		take(value, _fresh)
		Coop.world.end_showing()
		_fresh = false

func _hear(action: StringName, slot: int, arg: Variant) -> void:
	if action == &"grip":
		if arg is Array and arg.size() == 3 and arg[0] is String and arg[1] is bool and arg[2] is Vector2 \
				and arg[2].is_finite() and (_held.has(arg[0]) or _held.size() < 16):
			_grip(slot, [arg[0], arg[1], arg[2].limit_length(1.0)])
	else:
		act(action, slot, arg)

func _physics_process(delta: float) -> void:
	if Coop.guest:
		# What is heard and seen here comes from the host already.
		Coop.world.begin_showing()
		follow(delta)
		Coop.world.end_showing()
		return
	_drop_lost()
	run(delta)
	_share(delta)
	follow(delta)

## Tell the guest when it has changed, and once more for certain when it comes to rest.
func _share(delta: float) -> void:
	if not Coop.active:
		return
	if not Coop.together():
		_last = null
		_quiet = 0
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = RATE
	var now: Variant = state()
	if now != _last:
		_last = now.duplicate(true) if now is Array or now is Dictionary else now
		_quiet = 0
		Coop.tell(self, &"now", _last, true)
	elif _quiet == 0:
		_quiet = 1
		Coop.tell(self, &"now", _last)

## Shake the hands of this machine's player if they are near.
func feel(weak: float, strong: float, time: float, near := 6.0) -> void:
	for p in Pair.players():
		if Pair.is_local(p) and p.controlled and p.global_position.distance_to(global_position) < near:
			Settings.rumble(weak, strong, time)
