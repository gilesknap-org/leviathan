class_name ValveSet extends CoopPiece
# Five wheels with no labels and, behind thick glass, three cards that say which to open. Neither side is told what the
# other lacks: the cards are headed by crests, and only the wheels' side has today's crest. Then a main valve on the cards'
# side, whose needle is on the wheels' side. Dealt afresh for each new game.
#
# The cards' side is at x < 0 and the wheels' side at x > 0, both running from z = 0 to -length.

signal routed
signal solved

const WHEELS := 5
const CARDS := 3
const CRESTS := ["fish", "key", "bell"]
const DUMP := 1.35
const LEAK := 0.028

@export var length := 11.0
@export var half := 7.0

## Somebody in each half with the shutters down. Without it the wheels are locked, or one patient person could walk round.
var sealed := false

var deal := 0
var open_ := 0
var water := 0.0
var dumping := false
var is_routed := false
var main := 0.1
var held_for := 0.0
var done := false

var _today := 0
var _spokes: Array[int] = []
var _cards: Array[int] = []
var _band := 0.6
var _rims: Array[Node3D] = []
var _wheels: Array[Interactable] = []
var _surface: MeshInstance3D
var _volume: WaterVolume
var _needles: Array[Node3D] = []
var _main_needle: Node3D
var _main_wheel: Node3D
var _papers: Node3D
var _drain: Handle
var _turns: Array[Handle] = []

func _ready() -> void:
	super()
	_furnish()
	if deal == 0:
		deal = 1 + randi() % 100000
	_shuffle()

func _shuffle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = deal
	_today = rng.randi() % CARDS
	_band = rng.randf_range(0.5, 0.8)
	_spokes = [3, 4, 5, 6, 7]
	for i in range(WHEELS - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var keep := _spokes[i]
		_spokes[i] = _spokes[j]
		_spokes[j] = keep
	_cards = []
	while _cards.size() < CARDS:
		var bits := rng.randi() % 32
		var n := 0
		for i in WHEELS:
			n += bits >> i & 1
		if n in [2, 3] and bits not in _cards:
			_cards.append(bits)
	_dress()

## Which wheels, by position, today's card wants open.
func wanted() -> int:
	return _cards[_today]

func state() -> Variant:
	return [deal, open_, snappedf(water, 0.01), dumping, is_routed, snappedf(main, 0.005), done, sealed]

func save_state() -> Variant:
	return [deal, open_ if is_routed else 0, 0.0, false, is_routed, main if done else 0.1, done, false]

func take(value: Variant, _now: bool) -> void:
	if value[0] != deal:
		deal = value[0]
		_shuffle()
	open_ = value[1]
	water = value[2]
	dumping = value[3]
	if value[4] and not is_routed:
		is_routed = true
		routed.emit()
	main = value[5]
	sealed = value[7]
	if value[6] and not done:
		done = true
		solved.emit()

func act(action: StringName, _slot: int, arg: Variant) -> void:
	if action == &"turn" and arg is int and arg >= 0 and arg < WHEELS and sealed and not is_routed and not dumping:
		open_ ^= 1 << int(arg)

func wrong() -> int:
	var out := 0
	for i in WHEELS:
		if open_ >> i & 1 and not wanted() >> i & 1:
			out += 1
	return out

func run(delta: float) -> void:
	if done:
		water = move_toward(water, 0.0, 0.3 * delta)
		return
	if dumping:
		water = move_toward(water, 0.0, 0.45 * delta)
		dumping = water > 0.0
		return
	if not sealed:
		# Somebody has gone: drain, and leave everything as it was.
		water = move_toward(water, 0.0, 0.2 * delta)
		held_for = 0.0
		return
	if is_routed:
		water = move_toward(water, 0.0, 0.2 * delta)
		var turn := (1.0 if hands("Up") else 0.0) - (1.0 if hands("Down") else 0.0)
		main = clampf(main + turn * 0.16 * delta, 0.0, 1.0)
		var good := absf(main - _band) < 0.045 and turn == 0.0
		held_for = held_for + delta if good else 0.0
		if held_for > 1.2:
			done = true
			Sfx.play(&"power_up", global_position)
			solved.emit()
		return
	water += (LEAK * wrong() - (0.11 if hands("Drain") else 0.0)) * delta
	water = maxf(water, 0.0)
	if water >= DUMP:
		dumping = true
		open_ = 0
		Sfx.play(&"pipe_burst", global_position + Vector3(half * 0.5, 0, -length * 0.5))
	elif open_ == wanted():
		is_routed = true
		Sfx.play(&"objective", global_position)
		routed.emit()

func follow(delta: float) -> void:
	_surface.position.y = lerpf(_surface.position.y, water - 0.02, 1.0 - exp(-8.0 * delta))
	_surface.visible = water > 0.02
	_volume.position.y = water
	for i in WHEELS:
		var on := open_ >> i & 1 == 1
		_rims[i].rotation.z = lerp_angle(_rims[i].rotation.z, PI * 0.5 if on else 0.0, 1.0 - exp(-6.0 * delta))
		_rims[i].position.z = lerpf(_rims[i].position.z, 0.22 if on else 0.05, 1.0 - exp(-6.0 * delta))
		_wheels[i].enabled = sealed and not is_routed and not dumping
		_wheels[i].verb = "to shut this valve" if on else "to open this valve"
		# Waist deep, everything is slower.
		_wheels[i].hold_time = 0.7 if water < 0.8 else 1.5
	for i in _needles.size():
		_needles[i].rotation.z = lerp_angle(_needles[i].rotation.z, deg_to_rad(110.0 - 160.0 * water / DUMP + sin(Time.get_ticks_msec() * 0.01 + i) * 4.0), 1.0 - exp(-5.0 * delta))
	_main_needle.rotation.z = deg_to_rad(120.0 - 240.0 * main)
	_main_wheel.rotation.z = -main * TAU * 2.0
	for h in _turns:
		h.enabled = sealed and is_routed and not done
	_drain.enabled = sealed and not is_routed

# ---- furniture ---------------------------------------------------------

func _furnish() -> void:
	for i in WHEELS:
		var at := Vector3(half - 0.15, 1.45, -1.6 - i * (length - 3.0) / (WHEELS - 1))
		var mount := Build.joint(self, "Mount%d" % i, at, Vector3(0, -90, 0))
		Build.part(mount, Build.tube(0.2, 0.2, 0.25), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 0, -0.05), Vector3(90, 0, 0))
		_rims.append(Build.joint(mount, "Rim", Vector3(0, 0, 0.05)))
		var use := Interactable.new()
		use.name = "Wheel%d" % i
		use.hold_time = 0.7
		use.extra_reach = 0.3
		use.position.z = 0.25
		use.used.connect(func(p: Player) -> void: ask(&"turn", Pair.slot_of(p), i))
		mount.add_child(use)
		_wheels.append(use)
	_papers = Build.joint(self, "Papers", Vector3(-half + 0.016, 1.7, -length * 0.5), Vector3(0, 90, 0))
	# Drain, five metres from the cards.
	_drain = _handle("Drain", "to drain the room", Vector3(-half + 0.5, 1.1, -length + 0.8), 90.0)
	_turns = [_handle("Up", "to open the main valve", Vector3(-1.4, 1.2, -length + 0.5), 0.0), _handle("Down", "to shut the main valve", Vector3(-2.6, 1.2, -length + 0.5), 0.0)]
	_main_wheel = CoopKit.wheel(self, Vector3(-2.0, 1.75, -length + 0.4), 0.4, 6)
	Build.part(self, Build.tube(0.035, 0.035, 0.42), Build.paint("4a5055", 0.7, 0.5), Vector3(-2.0, 1.75, -length + 0.2), Vector3(90, 0, 0))
	for i in 4:
		_needles.append(CoopKit.dial(self, Vector3(-half + 0.025, 2.2, -length + 2.6 + i * 0.6), 90.0, 0.22))
	_main_needle = CoopKit.dial(self, Vector3(2.4, 1.8, -length + 0.025), 0.0, 0.45)
	var mark := Build.joint(_main_needle.get_parent(), "Band", Vector3(0, 0, 0.03))
	mark.set_meta(&"band", true)
	_surface = Build.part(self, Build.block(Vector3(half, 0.04, length), 0.01), _wet(), Vector3(half * 0.5, 0, -length * 0.5))
	_volume = WaterVolume.new()
	_volume.size = Vector3(half, 1.6, length)
	_volume.position = Vector3(half * 0.5, 0, -length * 0.5)
	add_child(_volume)

func _wet() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.22, 0.24, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	return m

func _handle(id: String, verb: String, at: Vector3, turn: float) -> Handle:
	var h := Handle.new()
	h.name = id
	h.verb = verb
	h.position = at
	h.rotation_degrees.y = turn
	Build.part(h, Build.tube(0.03, 0.03, 0.5), Build.paint("e39a3b", 0.4, 0.5), Vector3.ZERO, Vector3(20, 0, 0))
	Build.part(h, Build.tube(0.025, 0.025, 0.5), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 0, -0.25), Vector3(90, 0, 0))
	add_child(h)
	return h

## Everything that depends on the deal: spokes, cards, crests and the band on the dial.
func _dress() -> void:
	if not is_node_ready() and _papers == null:
		return
	for i in WHEELS:
		for child in _rims[i].get_children():
			child.free()
		CoopKit.wheel_into(_rims[i], 0.34, _spokes[i], "a03224")
		Build.part(_rims[i], Build.tube(0.03, 0.03, 0.24), Build.paint("4a5055", 0.7, 0.5), Vector3(0, 0, -0.12), Vector3(90, 0, 0))
	for child in _papers.get_children():
		child.free()
	for c in CARDS:
		var card := Build.joint(_papers, "Card%d" % c, Vector3((c - 1) * 1.45, 0, 0))
		Build.part(card, Build.block(Vector3(1.3, 1.5, 0.03), 0.004), Build.paint("d9d3c2", 0.0, 0.9))
		CoopKit.crest(card, CRESTS[c], Vector3(0, 0.5, 0.03), 0.28)
		# In order of spokes, not of place: the wheels must be described.
		for n in WHEELS:
			var spokes := n + 3
			var row := Build.joint(card, "Row%d" % n, Vector3(-0.35, 0.18 - n * 0.2, 0.03))
			CoopKit.wheel_into(row, 0.085, spokes, "2a2a2a")
			var open_here := _cards[c] >> _spokes.find(spokes) & 1 == 1
			var mark := Build.joint(card, "Mark%d" % n, Vector3(0.3, 0.18 - n * 0.2, 0.03))
			CoopKit.open_or_shut(mark, open_here, 0.07)
	var old := get_node_or_null(^"Crest")
	if old:
		old.free()
	var plate := Build.joint(self, "Crest", Vector3(1.6, 1.7, -length + 0.025))
	Build.part(plate, Build.block(Vector3(0.7, 0.7, 0.05)), Build.paint("4a5055", 0.8, 0.4))
	CoopKit.crest(plate, CRESTS[_today], Vector3(0, 0, 0.05), 0.4)
	var dial := _main_needle.get_parent()
	for child in dial.get_node(^"Band").get_children():
		child.free()
	for k in 3:
		var tick := Build.joint(dial.get_node(^"Band"), "T%d" % k, Vector3.ZERO, Vector3(0, 0, 120.0 - 240.0 * (_band + (k - 1) * 0.045)))
		Build.part(tick, Build.block(Vector3(0.03, 0.12, 0.01), 0.002), Build.paint("2a2a2a"), Vector3(0, 0.38, 0))
