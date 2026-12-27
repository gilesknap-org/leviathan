class_name CoopLine extends CoopPiece
# The Line: one per level, shared by the two suits. Holds what it is clipped to, how much is out, where it bends and
# what it carries. Each player's LineTool reads the controls and moves its own player; nothing here moves anybody.
#
# An end is "" (on the drum), "@0" or "@1" (a player's suit), or the key of an anchor ring.

signal clipped(slot: int)
signal let_go
signal tripped_enemy(enemy: Node)
signal shorted(at: Vector3)

const THROW := 14.0
const DRUM := 24.0
const SHORTEST := 1.2
const HAUL := 2.3
const PAY := 3.2
const CHEST := 1.1
const BREAKER := 2.0

static var current: CoopLine

var ends: Array = ["", ""]
var over := ""
## Metres between the ends when it is locked.
var length := 0.0
var locked := false
## Seconds until the breaker lets current through again.
var tripped := 0.0

## What each player is doing with it: see LineTool.report().
var grips := [{}, {}]
var path := RopePath.new()
var points := PackedVector3Array()
var used := 0.0

var _trip_wait := {}
var _rings := {}
## When this machine last had the line lying as the host does.
var _same := 0
var _lay := PackedVector3Array()

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _ready() -> void:
	super()
	process_physics_priority = 5
	add_child(LineView.new())
	for slot in 2:
		grips[slot] = _loose()

static func _loose() -> Dictionary:
	return {braced = false, reel = 0.0, hanging = false, grab = false, plug = "", load = 0.0}

# ---- the shared truth --------------------------------------------------

func state() -> Variant:
	return [ends[0], ends[1], over, snappedf(length, 0.01), locked, snappedf(tripped, 0.1), path.lay()]

## Never saved: after a load both players start with it on the drum.
func save_state() -> Variant:
	return null

func load_state(_value: Variant) -> void:
	pass

func take(value: Variant, _now: bool) -> void:
	var before := [ends[0], ends[1], over]
	ends = [value[0], value[1]]
	over = value[2]
	if [ends[0], ends[1], over] != before:
		_restrung(before)
		length = value[3]
	# This machine has been running the same sums; only lean towards the host's.
	length = lerpf(length, value[3], 0.35) if locked == value[4] else value[3]
	locked = value[4]
	if value[5] > 0.0 and tripped <= 0.0:
		_spark()
	tripped = value[5]
	_lay = value[6]

## Each machine bends the line round the corners it saw pass. Where the two have come out differently, one player would be
## held by a line that hangs slack for the other, who sees no reason to pay out: after a moment the host's way round
## counts, and goes on counting until this machine comes to the same by itself.
func _agree() -> void:
	var now := Time.get_ticks_msec()
	if points.size() < 2:
		_same = now
		return
	var theirs := path.bent(_lay, points[0], points[-1])
	if absf(RopePath.measure(theirs) - used) < 0.15:
		_same = now
	elif now - _same > 300:
		path.follow(_lay)
		points = theirs
		used = RopePath.measure(theirs)

func act(action: StringName, slot: int, arg: Variant) -> void:
	var before := [ends[0], ends[1], over]
	match action:
		&"clip": _clip(slot, str(arg))
		&"stow": ends = ["", ""]
	if ends[0] == "" or ends[1] == "":
		ends = ["", ""]
	if not strung():
		over = ""
	if [ends[0], ends[1], over] == before:
		return
	locked = false
	tripped = 0.0
	_restrung(before)
	length = maxf(used, SHORTEST)
	changed.emit()

func _clip(slot: int, what: String) -> void:
	var me := "@%d" % slot
	var other := "@%d" % (1 - slot)
	if what == other:
		ends = [me, other]
		over = ""
		return
	var ring := LineRing.find(get_tree(), what)
	if not ring:
		return
	if ring.running():
		if over == what:
			over = ""
		else:
			if not me in ends:
				ends = [me, other]
			over = what
		return
	if what in ends:
		# Take that end back, unless the other end is already mine.
		ends[ends.find(what)] = me if me not in ends else ""
	elif me in ends:
		ends[ends.find(me)] = what
	elif other in ends:
		# My partner has the line; the end that was not theirs goes where I aimed.
		ends = [other, what]
	else:
		ends = [me, what]

func _restrung(before: Array) -> void:
	path.thread(ring(over))
	_measure()
	if not strung():
		let_go.emit()
	elif before[0] != ends[0] or before[1] != ends[1] or before[2] != over:
		for slot in 2:
			if "@%d" % slot in ends:
				clipped.emit(slot)

# ---- asking about it ---------------------------------------------------

func strung() -> bool:
	return ends[0] != ""

func holds(slot: int) -> bool:
	return "@%d" % slot in ends

func ring(key: String) -> LineRing:
	if not key:
		return null
	if not is_instance_valid(_rings.get(key)):
		_rings[key] = LineRing.find(get_tree(), key)
	return _rings[key]

static func chest(player: Node3D) -> Vector3:
	return player.global_position + Vector3.UP * CHEST

## How high above the feet it is drawn to be fastened: lower on somebody who crouches.
static func belt(player: Player) -> float:
	return minf(CHEST - 0.08, player.motor.eye * 0.62)

func where(end: String) -> Vector3:
	if end.begins_with("@"):
		var who := Pair.by_slot(int(end.substr(1)))
		return chest(who) if who else Vector3.INF
	var at := ring(end)
	return at.global_position if at else Vector3.INF

## The other end from this player's.
func beyond(slot: int) -> String:
	return ends[1] if ends[0] == "@%d" % slot else ends[0]

## The point this player's part of the line goes to: the far end, or the nearest bend.
func pivot_for(slot: int) -> Vector3:
	if points.size() < 2:
		return Vector3.INF
	return points[1] if ends[0] == "@%d" % slot else points[-2]

## How much of the line lies past that point.
func spent_beyond(slot: int) -> float:
	if points.size() < 3:
		return 0.0
	var mine := points[0].distance_to(points[1]) if ends[0] == "@%d" % slot else points[-1].distance_to(points[-2])
	return used - mine

func firm(end: String) -> bool:
	if end.begins_with("@"):
		var grip: Dictionary = grips[int(end.substr(1))]
		return grip.braced or grip.plug != ""
	return end != ""

func taut() -> bool:
	return strung() and locked and used > length - 0.06

func hanging(end: String) -> bool:
	return end.begins_with("@") and bool(grips[int(end.substr(1))].hanging)

## How hard a ring is being pulled, in players: 1 with somebody hanging from it or hauling on it.
func load_on(key: String) -> float:
	if not strung() or not taut() or (key != over and key not in ends):
		return 0.0
	var out := 0.0
	for end: String in ends:
		if end != key and end.begins_with("@") and (hanging(end) or firm(end)):
			out = 1.0
	return out

## Players' worth of weight this player is holding up. You weigh what hangs from you.
func carried_by(slot: int) -> float:
	if not holds(slot) or over or not taut():
		return 0.0
	return 1.0 if hanging(beyond(slot)) else 0.0

# ---- each tick ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	_measure()
	if Coop.guest:
		_agree()
	if strung():
		_advance(delta)
	super(delta)
	# Everyone's own player has been moved by now or will be within the tick.
	_remember.call_deferred()

func _remember() -> void:
	if strung():
		path.remember(where(ends[0]), where(ends[1]))

func _measure() -> void:
	if not strung():
		points = PackedVector3Array()
		used = 0.0
		return
	var a := where(ends[0])
	var b := where(ends[1])
	if a == Vector3.INF or b == Vector3.INF:
		points = PackedVector3Array()
		used = 0.0
		return
	path.update(a, b, get_world_3d().direct_space_state)
	points = path.points(a, b)
	used = RopePath.measure(points)

## Pays out and takes in by itself like a seat belt, even from somebody braced. It catches when a player falls or climbs,
## when the winch is worked, when somebody is plugged in, or when both ends are fast.
func _advance(delta: float) -> void:
	var hold := firm(ends[0]) and firm(ends[1])
	var rate := 0.0
	for slot in 2:
		if holds(slot):
			var grip: Dictionary = grips[slot]
			hold = hold or grip.hanging or grip.grab or grip.plug != "" or grip.reel != 0.0
			rate += grip.reel * (HAUL if grip.reel < 0.0 else PAY)
	if not hold:
		locked = false
		length = maxf(used, SHORTEST)
		return
	if not locked:
		locked = true
		length = clampf(used, SHORTEST, DRUM)
	if rate < 0.0 and length > used + 0.05:
		# Nothing on it: slack comes in quickly.
		rate = -9.0
	length = clampf(length + rate * delta, SHORTEST, DRUM)
	# Whoever is on it may be stuck under something; do not wind up a spring.
	length = maxf(length, used - 0.5)

func run(delta: float) -> void:
	tripped = maxf(tripped - delta, 0.0)
	for end: String in ends:
		if end.begins_with("@") and not Pair.is_up(Pair.by_slot(int(end.substr(1)))) \
				or end != "" and not end.begins_with("@") and not ring(end):
			act(&"stow", 0, null)
			return
	if source() >= 0 and tripped <= 0.0:
		var dip := wet_at()
		if dip != Vector3.INF:
			tripped = BREAKER
			_spark(dip)
	_trip(delta)

# ---- current -----------------------------------------------------------

## The player plugged in at a live socket, or -1.
func source() -> int:
	if strung():
		for slot in 2:
			if holds(slot) and grips[slot].plug:
				var socket := PowerSocket.find(get_tree(), grips[slot].plug)
				if socket and socket.is_live():
					return slot
	return -1

## Who, or which ring, is alive at the far end: "" for nobody.
func energised() -> String:
	var from := source()
	return beyond(from) if from >= 0 and tripped <= 0.0 else ""

func shape(steps := 10) -> PackedVector3Array:
	return RopePath.hang(points, maxf(length - used, 0.0) + (0.06 if not taut() else 0.0), steps)

## The first place the line lies in water, or INF.
func wet_at() -> Vector3:
	if not strung() or points.size() < 2:
		return Vector3.INF
	for water: Node in get_tree().get_nodes_in_group(&"live_water"):
		for p in shape(8):
			var at: Vector3 = water.to_local(p)
			if absf(at.x) < water.size.x * 0.5 and absf(at.z) < water.size.z * 0.5 and at.y < 0.0 and at.y > -water.size.y:
				return p
	return Vector3.INF

func _spark(at := Vector3.INF) -> void:
	if at == Vector3.INF and points:
		at = points[points.size() / 2]
	if at != Vector3.INF:
		Fx.burst(&"sparks", at, Vector3.UP, 1.4)
		Fx.flash(at, Color("bfe4ff"), 5.0, 8.0, 0.25)
		Sfx.play(&"arc_overheat", at, -4.0)
		shorted.emit(at)

# ---- tripping what charges across it -----------------------------------

func _trip(delta: float) -> void:
	for id: int in _trip_wait.keys():
		_trip_wait[id] -= delta
		if _trip_wait[id] <= 0.0:
			_trip_wait.erase(id)
	if not strung() or used < 1.5 or not (taut() or not ends[0].begins_with("@") and not ends[1].begins_with("@")):
		return
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemy"):
		if _trip_wait.has(enemy.get_instance_id()) or not enemy.get("alive") or enemy.get("velocity").length() < 3.6 or _hooked_to(enemy):
			continue
		var feet := enemy.global_position
		for i in points.size() - 1:
			var near := Geometry3D.get_closest_points_between_segments(points[i], points[i + 1], feet + Vector3.UP * 0.25, feet + Vector3.UP * 1.3)
			if near[0].distance_to(near[1]) < enemy.get("body_radius") + 0.3:
				_trip_wait[enemy.get_instance_id()] = 3.0
				_topple(enemy, near[0])
				break

## Nothing trips over a line that is made fast to itself.
func _hooked_to(enemy: Node) -> bool:
	for end in ends:
		var at := ring(end) if not end.begins_with("@") else null
		if at and enemy.is_ancestor_of(at):
			return true
	return false

func _topple(enemy: Node3D, at: Vector3) -> void:
	Sfx.play(&"plate_tear", at)
	if enemy.has_method("is_charging") and enemy.is_charging() and enemy.has_method("_crash"):
		enemy.call("_crash")
	else:
		enemy.call("stagger")
	tripped_enemy.emit(enemy)
	Coop.tell(self, &"felt")

# ---- between machines --------------------------------------------------

func report(slot: int, grip: Dictionary) -> void:
	grips[slot] = grip
	if Coop.guest:
		Coop.ask(self, &"grips", grip, true)
	elif Coop.active:
		Coop.tell(self, &"grips", grip, true)

static func _is_grip(value: Variant) -> bool:
	if not value is Dictionary or value.size() != _loose().size():
		return false
	var pattern := _loose()
	for key: String in pattern:
		if typeof(value.get(key)) != typeof(pattern[key]) or value[key] is float and not is_finite(value[key]):
			return false
	value.reel = clampf(value.reel, -1.0, 1.0)
	return true

func coop_asked(player: Player, what: StringName, value: Variant) -> void:
	if what == &"grips":
		if _is_grip(value):
			grips[Pair.slot_of(player)] = value
	else:
		super(player, what, value)

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"grips":
		if Coop.guest:
			grips[0] = value
	elif what == &"felt":
		Settings.rumble(0.5, 1.0, 0.25)
	else:
		super(what, value)
