class_name BoilerPuzzle extends QuietPuzzle
# Station Nine's boiler room. Eight of steam goes into a wall of pipes that turn. It halves wherever a pipe divides.
# The frozen shaft door wants four, the cage oil wants two, and nothing may leak.
# The first way everyone finds gives four and four. To give the oil less, somebody else must be given some:
# the tea urn, which the sign beside it calls a thief.
# For two the gauges, the steam and the urn's tap are at a desk by the door, out of sight of the pipes: steam_desk.gd.

const W := 6
const H := 4
const TILE := 0.6
## Middle of the top left tile.
const FIRST := Vector3(-1.6, 3.0, -9.7)
const HEAD := 8.0
## I straight, L bend, T divides, . a blank plate. Found by tools/puzzles/boiler_search.py: one tempting wrong answer, one right.
const KINDS := [".LLITI", "T.ILLL", "LLLTLL", "ILLILI"]
const START := [".┘└│┴│", "┤.─┐└┌", "┐└┐┴└┘", "─┐┌─┌│"]
const RIGHT := ["  ┌─┬─", "  │┌┘ ", " ┌┘├┐ ", "─┘ │└─"]
## The tempting answer: everything tight, four and four.
const TEMPTING := ["  ┌─┬─", "  │ └┐", " ┌┘ ┌┘", "─┘  └─"]
const TURNS := {
	"I": ["│", "─", "│", "─"],
	"L": ["└", "┌", "┐", "┘"],
	"T": ["┴", "├", "┬", "┤"],
}
## Openings at place 0. Sides: 0 up, 1 right, 2 down, 3 left.
const OPEN := {"I": [0, 2], "L": [0, 1], "T": [0, 1, 3], ".": []}
const DIR: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const ENTRY := Vector2i(0, 3)
## Where pipes leave the wall: tile, side, what is wanted.
const OUT := {
	door = [Vector2i(5, 0), 1, 4.0],
	oil = [Vector2i(5, 3), 1, 2.0],
	urn = [Vector2i(3, 3), 2, -1.0],
}
const HOT := Color("ffb45e")
const RED := "paint_red"

## For tests and pictures: the room for two, though nobody plays.
static var for_two := false

var flow := {}
## Null for one player.
var desk: SteamDesk
var _bands := {}
var _want := {}
var _jets: Array[Node3D] = []
var _dials := {}
var _flags := {}
var _frost: Array[Node3D] = []
var _runs := {}
var _thaw := 0.0
var _boil: AudioStreamPlayer3D
var _hiss: AudioStreamPlayer3D
var _through: AudioStreamPlayer3D
var _lid: Node3D
var _urn_steam: GPUParticles3D
var _sang := false
var _oil_bubbles: GPUParticles3D
var _cold: LightFixture

static func tile_name(t: Vector2i) -> String:
	return "Pipe_%d_%d" % [t.x, t.y]

static func tile_at(t: Vector2i) -> Vector3:
	return FIRST + Vector3(t.x * TILE, -t.y * TILE, 0)

# ---- the steam ---------------------------------------------------------

func openings(t: Vector2i) -> Array:
	var turn := at(tile_name(t))
	return OPEN[KINDS[t.y][t.x]].map(func(s: int) -> int: return (s + turn) % 4)

## Follow the steam: legs = {"x,y,side": [pressure, steps from the boiler]}, leaks = [[tile, side, pressure]], out = {door, oil, urn},
## way = tiles in order, shut = it stands before the urn's closed tap.
func follow(tap := true) -> Dictionary:
	var run := _trace([])
	if tap or run.out.urn == 0.0:
		return run
	# Nothing passes a closed tap: the pipe up to it stands full, and the last fork gives all it has to its other side.
	var t: Vector2i = OUT.urn[0]
	var side: int = OUT.urn[1]
	var still := {}
	while openings(t).size() == 2:
		for s: int in openings(t):
			still["%d,%d,%d" % [t.x, t.y, s]] = run.legs["%d,%d,%d" % [t.x, t.y, s]]
		if t == ENTRY:
			return {legs = still, leaks = [], out = {door = 0.0, oil = 0.0, urn = 0.0}, way = run.way, shut = true}
		side = run.from[t][1]
		t = run.from[t][0]
	var out := _trace([t, side])
	out.legs.merge(still)
	out.shut = true
	return out

## `dead` is a tile and a side of it that takes nothing.
func _trace(dead: Array) -> Dictionary:
	var legs := {}
	var leaks := []
	var out := {door = 0.0, oil = 0.0, urn = 0.0}
	var way: Array[Vector2i] = []
	var from := {}
	var todo := [[ENTRY, 3, HEAD, 0]]
	while todo:
		var now: Array = todo.pop_front()
		var t: Vector2i = now[0]
		var enter: int = now[1]
		var p: float = now[2]
		var inside := t.x >= 0 and t.x < W and t.y >= 0 and t.y < H
		if not inside or KINDS[t.y][t.x] == "." or t in way or enter not in openings(t):
			# Nothing to go into: it blows off at the joint it came from.
			leaks.append([t + DIR[enter], (enter + 2) % 4, p])
			continue
		way.append(t)
		from[t] = [t + DIR[enter], (enter + 2) % 4]
		legs["%d,%d,%d" % [t.x, t.y, enter]] = [p, now[3]]
		var on := openings(t).filter(func(s: int) -> bool: return s != enter and dead != [t, s])
		var share := p / on.size()
		for s: int in on:
			legs["%d,%d,%d" % [t.x, t.y, s]] = [share, now[3] + 0.5]
			var end := ""
			for id: String in OUT:
				if OUT[id][0] == t and OUT[id][1] == s:
					end = id
			if end:
				out[end] = share
			else:
				todo.append([t + DIR[s], (s + 2) % 4, share, now[3] + 1])
	return {legs = legs, leaks = leaks, out = out, way = way, from = from, shut = false}

func _is_right() -> bool:
	return flow.leaks.is_empty() and flow.out.door == 4.0 and flow.out.oil == 2.0 and (not desk or desk.sure())

func next_move() -> Array:
	# From the boiler onwards, the first pipe that is not as it should be.
	var here := ENTRY
	var todo: Array[Vector2i] = [here]
	var seen := {}
	while todo:
		var t: Vector2i = todo.pop_front()
		seen[t] = true
		var kind: String = KINDS[t.y][t.x]
		var sign_: String = RIGHT[t.y][t.x]
		var p := piece(tile_name(t))
		if TURNS[kind][p.value] != sign_:
			var best := -1
			for i in 4:
				if TURNS[kind][i] == sign_ and (best < 0 or posmod(i - p.value, 4) < posmod(best - p.value, 4)):
					best = i
			return [p, best]
		for s: int in openings(t):
			var n := t + DIR[s]
			if n.x >= 0 and n.x < W and n.y >= 0 and n.y < H and RIGHT[n.y][n.x] != " " and not seen.has(n) and n not in todo:
				todo.append(n)
	return []

func _hint_branch() -> String:
	if desk and not desk.whole():
		var would := follow(desk.tap)
		if hints == 1:
			return "_d"
		if would.shut:
			return "_c"
		return "_b" if would.leaks.is_empty() and would.out.oil == 4.0 else ""
	return "_b" if flow.leaks.is_empty() and flow.out.oil == 4.0 else ""

## The desk has let steam in or shut it off, or two have become one.
func steam_changed(now: bool) -> void:
	_refresh(now)
	for id: String in _runs:
		_show_run(id)
	for i in _lids.size():
		if now:
			_lids[i].rotation.x = _lid_at()
		else:
			create_tween().tween_property(_lids[i], "rotation:x", _lid_at(), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if not now and is_solved == false:
		check()

## Two read the gauges at the desk; here they have their lids down.
func _lid_at() -> float:
	return deg_to_rad(-168.0) if desk.whole() else 0.0

## At the pipes two see where the steam is, and not how much.
func _tells() -> bool:
	return not desk or desk.whole()

func _refresh(now: bool) -> void:
	flow = follow(not desk or desk.tap_open()) if not desk or desk.flows() else {legs = {}, leaks = [], out = {door = 0.0, oil = 0.0, urn = 0.0}, way = [], shut = false}
	_want = flow.legs
	for id: String in _dials:
		var p: float = flow.out[id]
		var dial: PressureDial = _dials[id]
		if now:
			dial.show_now(p)
		else:
			dial.reading = p
		dial.please(p == OUT[id][2])
		if desk:
			desk.gauges[id].reading = p
			desk.gauges[id].please(p == OUT[id][2])
	_flag("door", flow.out.door == 4.0 and _tells(), now)
	_flag("oil", flow.out.oil == 2.0 and _tells(), now)
	_flag("tight", flow.leaks.is_empty() and (not desk or desk.flows()), now)
	for i in _jets.size():
		var on: bool = i < flow.leaks.size()
		var jet := _jets[i]
		(jet.get_child(0) as GPUParticles3D).emitting = on
		if on:
			var leak: Array = flow.leaks[i]
			var d := DIR[leak[1]]
			var out := Vector3(d.x, -d.y, 0)
			jet.position = tile_at(leak[0]) + out * TILE * 0.47 + Vector3(0, 0, 0.02)
			jet.basis = Basis.looking_at((out + Vector3(0, 0.25, 0.9)).normalized(), Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT)
			(jet.get_child(0) as GPUParticles3D).amount_ratio = clampf(leak[2] / HEAD, 0.3, 1.0)
	if now:
		for key: String in _bands:
			var w: float = _want[key][0] if _want.has(key) else 0.0
			_band(key, w)

var _flow_age := 0.0
func _process(delta: float) -> void:
	# Steam runs along the pipes; a leg fills only once the one before it has.
	for key: String in _bands:
		var goal: float = _want[key][0] if _want.has(key) else 0.0
		var was: float = _bands[key].p
		if is_equal_approx(was, goal):
			continue
		if goal > was and not _fed(key):
			continue
		_band(key, move_toward(was, goal, delta * (46.0 if goal > was else 26.0)))
	var loud := 0.0
	for leak: Array in flow.get("leaks", []):
		loud += leak[2]
	if _hiss:
		_hiss.volume_db = lerpf(_hiss.volume_db, linear_to_db(clampf(loud / HEAD * 0.4, 0.0001, 0.5)), 1.0 - exp(-8.0 * delta))
		if flow.get("leaks", []):
			_hiss.position = _jets[0].position
	if _through:
		_through.volume_db = lerpf(_through.volume_db, -60.0 if desk and not desk.flows() else -14.0 if loud == 0.0 else -24.0, 1.0 - exp(-3.0 * delta))
	var boiling: bool = flow.get("out", {}).get("urn", 0.0) >= 2.0
	if _boil:
		_boil.volume_db = lerpf(_boil.volume_db, -12.0 if boiling else -60.0, 1.0 - exp(-1.5 * delta))
		_urn_steam.emitting = boiling
		var hop := absf(sin(Time.get_ticks_msec() * 0.021)) * 0.012 if boiling else 0.0
		_lid.position.y = lerpf(_lid.position.y, hop, 1.0 - exp(-14.0 * delta))
		if boiling and not _sang:
			_sang = true
			if _age > 1.0:
				PuzzleSound.play(&"whistle", _lid.global_position, -4.0, 1.0, 5.0)
		elif not boiling:
			_sang = false
	if _oil_bubbles:
		_oil_bubbles.emitting = flow.get("out", {}).get("oil", 0.0) >= 1.0
		_oil_bubbles.speed_scale = 0.5 if flow.get("out", {}).get("oil", 0.0) <= 2.0 or not _tells() else 2.4

func _fed(key: String) -> bool:
	var mine: float = _want[key][1]
	for other: String in _want:
		if _want[other][1] < mine and _want[other][1] >= mine - 0.5 and _bands.has(other) and _bands[other].p < _want[other][0] * 0.7:
			return false
	return true

## How wide every band is while the pressure is not to be seen.
const SAME := 0.45

## The sight glass along a leg: as wide as the pressure in it, so halves can be seen.
func _band(key: String, p: float) -> void:
	var b: Dictionary = _bands[key]
	b.p = p
	var node: MeshInstance3D = b.node
	node.visible = p > 0.05
	node.scale = Vector3(p / HEAD if _tells() else SAME, 1, 1)

# ---- the answer --------------------------------------------------------

func _celebrate(now: bool) -> void:
	_board_says(true)
	if now:
		for f in _frost:
			f.queue_free()
		_frost.clear()
		if _cold:
			_cold.base_energy = 0.0
		return
	PuzzleSound.play(&"clunk", tile_at(Vector2i(5, 0)), 0.0)
	var i := 0
	for f in _frost:
		var tween := create_tween()
		tween.tween_interval(0.5 + i * 0.16)
		tween.tween_callback(func() -> void:
			if i_mod(f, 4):
				PuzzleSound.play(&"ice", f.global_position, -5.0)
				Sfx.play(&"drip", f.global_position, -4.0))
		tween.tween_property(f, "scale", Vector3(0.6, 0.02, 0.6), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(f, "position:y", f.position.y - 0.1, 0.8)
		tween.tween_callback(f.queue_free)
		i += 1
	_frost.clear()
	var last := create_tween()
	last.tween_interval(0.6 + i * 0.16)
	last.tween_callback(func() -> void:
		PuzzleSound.play(&"handbell", Vector3(3.9, 2, -9.6), -4.0))
	if _cold:
		create_tween().tween_property(_cold, "base_energy", 0.0, 4.0)

static func i_mod(f: Node3D, n: int) -> bool:
	return int(f.get_meta(&"n", 0)) % n == 0

# ---- building ----------------------------------------------------------

func _build() -> void:
	var m := Mold.new()
	Shell.station(m, size, {lower = "paint_green", upper = "paint_cream", trim = "steel_dark", floor = "floor_plate", surface = &"metal", dado = 1.25, rib = 2.0})
	m.build(self, "Shell")
	_wall()
	_boiler()
	_mains()
	_oil()
	_urn()
	_board()
	_nest()
	_lights()
	_steam_things()
	if Coop.active and Coop.paired or for_two:
		_for_two()

var _lids: Array[Node3D] = []

## The desk by the door, and lids on the gauges here.
func _for_two() -> void:
	desk = SteamDesk.new()
	desk.name = "Desk"
	desk.puzzle = self
	desk.position = Vector3(3.1, 0, -2.4)
	add_child(desk)
	for id: String in _dials:
		var dial: PressureDial = _dials[id]
		var r := dial.radius * 1.13
		var lid := Node3D.new()
		lid.name = "Lid_" + id
		lid.position = dial.position + Vector3(0, r + 0.02, dial.radius * 0.42)
		add_child(lid)
		_lids.append(lid)
		var m := Mold.new()
		m.grime = 0.15
		m.lathe("brass", [Vector2(r, 0), Vector2(r, 0.03), Vector2(r * 0.94, 0.045), Vector2(r * 0.6, 0.06), Vector2(0, 0.066)], Mold.turned(Vector3(0, -r - 0.02, 0), 0, 90), 36)
		m.drum("steel_dark", 0.016, 0.12, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.06, 0, 0.01)), 10)
		m.block("brass", Vector3(0.09, 0.05, 0.014), Vector3(0, -0.02, 0.02), 0.004)
		m.drum("wood_dark", 0.016, 0.03, Mold.turned(Vector3(0, -r * 1.75, 0.04), 0, 90), 12)
		m.build(lid, "Lid")
	_label(say("sign_gauges"), Vector3(2.47, 2.02, -9.965))

## The board of pipes.
func _wall() -> void:
	var m := Mold.new()
	var mid := tile_at(Vector2i(0, 0)).lerp(tile_at(Vector2i(W - 1, H - 1)), 0.5)
	var wide := Vector2(W, H) * TILE
	m.grime = 0.3
	m.block("steel_dark", Vector3(wide.x + 0.3, wide.y + 0.3, 0.12), Vector3(mid.x, mid.y, -9.93), 0.02)
	for s: float in [-1.0, 1.0]:
		m.block("brass", Vector3(wide.x + 0.36, 0.05, 0.1), Vector3(mid.x, mid.y + s * (wide.y * 0.5 + 0.13), -9.87), 0.01)
		m.block("brass", Vector3(0.05, wide.y + 0.36, 0.1), Vector3(mid.x + s * (wide.x * 0.5 + 0.13), mid.y, -9.87), 0.01)
		m.block("steel_dark", Vector3(0.14, 0.95, 0.156), Vector3(mid.x + s * (wide.x * 0.5 - 0.1), 0.42, -9.9), 0.015)
	m.solid_box(Vector3(wide.x + 0.3, wide.y + 1.0, 0.36), Vector3(mid.x, mid.y - 0.3, -9.86))
	# Seats: a shallow round pan behind every pipe.
	for y in H:
		for x in W:
			var p := tile_at(Vector2i(x, y))
			if KINDS[y][x] == ".":
				m.block("paint_green", Vector3(TILE - 0.05, TILE - 0.05, 0.05), Vector3(p.x, p.y, -9.86), 0.012)
				for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					m.drum("brass", 0.014, 0.014, Mold.turned(Vector3(p.x + c.x * 0.22, p.y + c.y * 0.22, -9.84), 0, 90), 8)
			else:
				m.lathe("steel", [Vector2(0.29, 0), Vector2(0.29, 0.03), Vector2(0.27, 0.035), Vector2(0.25, 0.012), Vector2(0, 0.012)], Mold.turned(Vector3(p.x, p.y, -9.87), 0, 90), 28)
	m.build(self, "Board")
	for y in H:
		for x in W:
			if KINDS[y][x] != ".":
				_pipe(Vector2i(x, y))

func _pipe(t: Vector2i) -> void:
	var kind: String = KINDS[t.y][t.x]
	var p := TurnPiece.new()
	p.verb = "Turn the pipe"
	p.tick_sound = &"pipe_turn"
	p.rest_sound = &""
	p.extra_reach = 1.6
	p.pitch = 1.0 + 0.03 * ((t.x * 3 + t.y) % 5 - 2)
	p.box = AABB(Vector3(-0.28, -0.28, -0.1), Vector3(0.56, 0.56, 0.24))
	add_piece(p, tile_name(t), tile_at(t))
	start_at(p, TURNS[kind].find(START[t.y][t.x]))
	var m := Mold.new()
	m.grime = 0.08
	var legs: Array = OPEN[kind]
	for s: int in legs:
		var d := Vector3(DIR[s].x, -DIR[s].y, 0)
		m.tube("copper", [Vector3.ZERO, d * 0.27], 0.068, 14)
		m.lathe("brass", [Vector2(0.066, 0), Vector2(0.092, 0), Vector2(0.092, 0.03), Vector2(0.066, 0.03)], Mold.along(d * 0.262, d), 18)
		# The slot the sight glass sits in.
		var side := Vector3(-d.y, d.x, 0)
		m.block("window_dark", Vector3(0.056, 0.2, 0.02), Transform3D(Basis(side, d, Vector3(0, 0, 1) if side.cross(d).z > 0 else Vector3(0, 0, -1)), d * 0.145 + Vector3(0, 0, 0.062)), 0.004)
	m.ball("brass" if kind == "T" else "copper", 0.088 if kind != "T" else 0.1, Vector3.ZERO, 18)
	m.drum("brass", 0.045, 0.022, Mold.turned(Vector3(0, 0, 0.075 if kind != "T" else 0.088), 0, 90), 6)
	# What it turns on
	m.drum("steel_dark", 0.05, 0.12, Mold.turned(Vector3(0, 0, -0.17), 0, 90), 12)
	m.build(p.body, "Pipe")
	for i in legs.size():
		var d := Vector3(DIR[legs[i]].x, -DIR[legs[i]].y, 0)
		var node := _strip(p.body, d * 0.145 + Vector3(0, 0, 0.074), d, 0.196)
		# Bands belong to a side of the wall, not of the piece: see _band_key().
		node.set_meta(&"leg", legs[i])
		_legs.append([t, legs[i], node])
	p.moved.connect(func(_p: PuzzlePiece) -> void: _rekey())
	if t == Vector2i(W - 1, H - 1):
		_rekey()

var _legs := []

## Which strip shows which side, now that pieces have turned.
func _rekey() -> void:
	var was := {}
	for row: Array in _legs:
		was[row[2]] = 0.0
	for key: String in _bands:
		was[_bands[key].node] = _bands[key].p
	_bands.clear()
	for row: Array in _legs:
		var t: Vector2i = row[0]
		var side := (int(row[1]) + at(tile_name(t))) % 4
		_bands["%d,%d,%d" % [t.x, t.y, side]] = {node = row[2], p = was[row[2]]}

static var _hot_glass: StandardMaterial3D
func _strip(parent: Node3D, at_: Vector3, along: Vector3, long: float, wide := 0.05) -> MeshInstance3D:
	if not _hot_glass:
		_hot_glass = PuzzleLook.glow(HOT, 2.6, true)
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(wide, long, 0.006)
	box.material = _hot_glass
	node.mesh = box
	node.position = at_
	node.set_meta(&"no_rim", true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.basis = Basis(along.cross(Vector3.BACK), along, Vector3.BACK)
	# Scaling keeps the turn: put it on a child-free node of its own.
	var holder := Node3D.new()
	holder.transform = node.transform
	node.transform = Transform3D.IDENTITY
	parent.add_child(holder)
	holder.add_child(node)
	node.visible = false
	return node

func _more() -> Dictionary:
	return {}

func _more_back(_data: Dictionary) -> void:
	_rekey()

## The boiler itself: an iron drum on its feet with a fire in it.
func _boiler() -> void:
	var m := Mold.new()
	var c := Vector3(-4.15, 0, -8.35)
	m.grime = 0.35
	m.drum("concrete", 1.25, 0.14, c, 28, 0.02)
	m.lathe("paint_red", [Vector2(0, 0.14), Vector2(1.02, 0.14), Vector2(1.05, 0.2), Vector2(1.05, 2.5), Vector2(0.98, 2.78), Vector2(0.7, 3.04), Vector2(0.24, 3.16), Vector2(0, 3.16)], c, 36, 50.0)
	for y: float in [0.34, 1.28, 2.36]:
		m.lathe("brass", [Vector2(1.04, 0), Vector2(1.075, 0), Vector2(1.075, 0.07), Vector2(1.04, 0.07)], c + Vector3(0, y, 0), 36)
		for i in 20:
			var a := TAU * i / 20.0
			m.ball("brass", 0.016, c + Vector3(cos(a) * 1.078, y + 0.035, sin(a) * 1.078), 8)
	# Flue
	m.tube("steel_dark", [c + Vector3(0, 3.1, 0), c + Vector3(0, 5.0, 0)], 0.2, 16, false)
	for y: float in [3.2, 3.9, 4.6]:
		m.lathe("steel_dark", [Vector2(0.2, 0), Vector2(0.25, 0), Vector2(0.25, 0.06), Vector2(0.2, 0.06)], c + Vector3(0, y, 0), 18)
	m.solid_drum(1.08, 3.2, c)
	# Fire door, facing the way in and a little towards the pipes.
	var face := Transform3D(Basis(Vector3.UP, deg_to_rad(24)), c + Basis(Vector3.UP, deg_to_rad(24)) * Vector3(0, 0.82, 1.0))
	m.place = face
	m.grime = 0.45
	m.block("steel_dark", Vector3(0.86, 0.7, 0.16), Vector3(0, 0, 0), 0.03)
	for i in 5:
		m.block("steel_dark", Vector3(0.62, 0.035, 0.06), Vector3(0, -0.2 + i * 0.1, 0.105), 0.01)
	for s: float in [-1.0, 1.0]:
		m.block("steel_dark", Vector3(0.07, 0.62, 0.07), Vector3(s * 0.34, 0, 0.1), 0.012)
		m.block("steel_dark", Vector3(0.7, 0.07, 0.07), Vector3(0, s * 0.27, 0.1), 0.012)
	m.tube("brass", [Vector3(0.36, 0.1, 0.12), Vector3(0.36, 0.1, 0.2), Vector3(0.36, -0.12, 0.2), Vector3(0.36, -0.12, 0.12)], 0.014, 8)
	m.place = Transform3D.IDENTITY
	# The main to the pipe wall.
	var y0 := tile_at(ENTRY).y
	m.grime = 0.1
	m.tube("copper", [c + Vector3(0.9, y0, -0.7), Vector3(-2.9, y0, -9.7), Vector3(-1.9, y0, -9.7)], 0.085, 16)
	for x: float in [-2.55, -1.96]:
		m.lathe("brass", [Vector2(0.08, 0), Vector2(0.12, 0), Vector2(0.12, 0.045), Vector2(0.08, 0.045)], Mold.along(Vector3(x, y0, -9.7), Vector3.RIGHT), 18)
	m.tube("copper", [Vector3(-2.3, y0, -9.7), Vector3(-2.3, y0 + 0.32, -9.7)], 0.03, 10)
	m.block("window_dark", Vector3(0.36, 0.056, 0.02), Vector3(-2.18, y0, -9.62), 0.004)
	m.build(self, "Boiler")
	var fire := MeshInstance3D.new()
	var glow := BoxMesh.new()
	glow.size = Vector3(0.6, 0.5, 0.02)
	glow.material = PuzzleLook.glow(Color("ff7a24"), 3.4)
	fire.mesh = glow
	fire.transform = face * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.082))
	add_child(fire)
	var strip := _strip(self, Vector3(-2.18, y0, -9.606), Vector3.RIGHT, 0.34)
	strip.visible = true
	# Its own gauge always says eight.
	var dial := PressureDial.new()
	dial.radius = 0.15
	dial.position = Vector3(-2.3, y0 + 0.46, -9.72)
	add_child(dial)
	dial.show_now(HEAD)
	PuzzleSound.loop(&"boiler_loop", fire, -11.0, 3.0)
	Shell.light(self, face * Vector3(0, 0, 0.7), Color("ff7a2c"), 2.4, 5.5, false, "amber")

## The two pipes that leave to the right, with their gauges; and the frost on the first.
func _mains() -> void:
	var m := Mold.new()
	var y := tile_at(OUT.door[0]).y
	var z := -9.7
	var way := [Vector3(1.7, y, z), Vector3(5.75, y, z), Vector3(5.75, 4.35, z), Vector3(5.75, 4.35, -0.22), Vector3(0.0, 4.35, -0.22), Vector3(0.0, 4.35, 0.303)]
	var fine := _rounded(way, 0.22)
	m.tube("copper", fine, 0.085, 14)
	for x: float in [1.75, 3.35, 5.2]:
		m.lathe("brass", [Vector2(0.08, 0), Vector2(0.125, 0), Vector2(0.125, 0.05), Vector2(0.08, 0.05)], Mold.along(Vector3(x, y, z), Vector3.RIGHT), 18)
	for k: float in [-7.5, -5.0, -2.5]:
		m.lathe("brass", [Vector2(0.08, 0), Vector2(0.125, 0), Vector2(0.125, 0.05), Vector2(0.08, 0.05)], Mold.along(Vector3(5.75, 4.35, k), Vector3.BACK), 18)
		m.block("steel_dark", Vector3(0.3, 0.04, 0.05), Vector3(5.88, 4.262, k + 0.2), 0.006)
	for k: float in [4.2, 2.4, 0.7]:
		m.block("steel_dark", Vector3(0.05, 0.04, 0.34), Vector3(k, 4.262, -0.16), 0.006)
	for x: float in [2.9, 4.6]:
		m.block("steel_dark", Vector3(0.05, 0.08, 0.26), Vector3(x, y, -9.9), 0.006)
	# Gauge on a short neck.
	m.tube("copper", [Vector3(2.45, y, z), Vector3(2.45, y - 0.28, z)], 0.035, 10)
	m.block("window_dark", Vector3(0.42, 0.056, 0.02), Vector3(2.02, y, z + 0.08), 0.004)
	m.build(self, "Mains")
	_dial("door", Vector3(2.45, y - 0.55, z - 0.06), "SHAFT DOOR")
	_out_strip("door", Vector3(2.02, y, z + 0.094), Vector3.RIGHT, 0.4)
	_label("SHAFT DOOR", Vector3(4.25, y - 0.2, z + 0.02))
	# Frost: lumps along the pipe, and icicles under it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color("dfeef4")
	ice.roughness = 0.35
	ice.emission_enabled = true
	ice.emission = Color("8fb6c8")
	ice.emission_energy_multiplier = 0.16
	ice.rim_enabled = true
	ice.rim = 0.7
	var run := 0.0
	var n := 0
	var gone := 1.75
	for i in fine.size() - 1:
		var a: Vector3 = fine[i]
		var b: Vector3 = fine[i + 1]
		var long := a.distance_to(b)
		var t := 0.0
		while t < long:
			if run > gone:
				gone += rng.randf_range(0.3, 0.42)
				var lump := Node3D.new()
				lump.position = a.lerp(b, t / long)
				lump.set_meta(&"n", n)
				add_child(lump)
				_frost.append(lump)
				var f := Mold.new()
				var d := (b - a).normalized()
				for k in 5:
					f.ball("", rng.randf_range(0.1, 0.135), Mold.along(d * rng.randf_range(-0.2, 0.2) + Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.02, 0.04), rng.randf_range(-0.03, 0.03)), d), 14, rng.randf_range(1.0, 1.6))
				if absf(d.y) < 0.5:
					for k in rng.randi_range(1, 3):
						var p := d * rng.randf_range(-0.17, 0.17) + Vector3(0, -0.08, 0)
						var drop := rng.randf_range(0.12, 0.4)
						f.tube("", [p, p + Vector3(0, -drop * 0.5, 0), p + Vector3(0, -drop, 0)], [0.024, 0.013, 0.001], 7, false)
				f.build(lump, "Ice", {"": ice})
				n += 1
			t += 0.05
			run += 0.05

func _dial(id: String, at_: Vector3, title: String) -> void:
	var dial := PressureDial.new()
	dial.radius = 0.24
	dial.wanted = OUT[id][2]
	dial.title = title
	dial.position = at_
	add_child(dial)
	_dials[id] = dial

func _out_strip(id: String, at_: Vector3, along: Vector3, long: float) -> void:
	var node := _strip(self, at_, along, long)
	_runs[id] = node
	changed.connect(func() -> void: _show_run(id))
	ready.connect(func() -> void: _show_run(id))

func _show_run(id: String) -> void:
	var p: float = flow.out[id]
	var node: MeshInstance3D = _runs[id]
	node.visible = p > 0.0
	node.scale.x = maxf(p / HEAD if _tells() else SAME, 0.01)

func _label(text: String, at_: Vector3, wide := 0.0) -> void:
	var m := Mold.new()
	var w := wide if wide else text.length() * 0.052 + 0.1
	m.block("ceramic", Vector3(w, 0.13, 0.014), at_, 0.004)
	for s: float in [-1.0, 1.0]:
		m.drum("brass", 0.008, 0.008, Mold.turned(at_ + Vector3(s * (w * 0.5 - 0.022), 0, 0.006), 0, 90), 8)
	m.build(self, "Label")
	Shell.letters(self, text, 0.056, at_ + Vector3(0, 0, 0.0085))

## Corners made round.
static func _rounded(way: Array, r: float) -> Array:
	var out := [way[0]]
	for i in range(1, way.size() - 1):
		var a: Vector3 = way[i - 1]
		var b: Vector3 = way[i]
		var c: Vector3 = way[i + 1]
		var from := b + (a - b).normalized() * r
		var to := b + (c - b).normalized() * r
		for k in 7:
			var t := k / 6.0
			out.append(from.lerp(b, t).lerp(b.lerp(to, t), t))
	out.append(way[way.size() - 1])
	return out

## The cage oil: a glass tank that is warmed. Two makes it golden and lazy; four boils it.
func _oil() -> void:
	var m := Mold.new()
	var y := tile_at(OUT.oil[0]).y
	var c := Vector3(3.35, 0, -9.35)
	m.tube("copper", _rounded([Vector3(1.7, y, -9.7), Vector3(2.75, y, -9.7), Vector3(2.75, 0.52, -9.7), Vector3(3.05, 0.52, -9.5)], 0.14), 0.07, 14)
	m.lathe("brass", [Vector2(0.068, 0), Vector2(0.11, 0), Vector2(0.11, 0.045), Vector2(0.068, 0.045)], Mold.along(Vector3(1.75, y, -9.7), Vector3.RIGHT), 18)
	m.block("window_dark", Vector3(0.3, 0.056, 0.02), Vector3(2.02, y, -9.625), 0.004)
	m.tube("copper", [Vector3(2.45, y, -9.7), Vector3(2.45, y + 0.12, -9.7)], 0.035, 10)
	m.drum("steel_dark", 0.4, 0.34, c, 28, 0.02)
	m.drum("brass", 0.38, 0.06, c + Vector3(0, 0.34, 0), 28)
	m.lathe("brass", [Vector2(0, 0.2), Vector2(0.12, 0.17), Vector2(0.36, 0.08), Vector2(0.39, 0.06), Vector2(0.39, 0), Vector2(0, 0)], c + Vector3(0, 1.28, 0), 28)
	for i in 4:
		var a := TAU * i / 4.0 + 0.6
		m.tube("brass", [c + Vector3(cos(a) * 0.36, 0.38, sin(a) * 0.36), c + Vector3(cos(a) * 0.36, 1.3, sin(a) * 0.36)], 0.012, 8)
	# On to the cage winch.
	m.tube("copper", _rounded([c + Vector3(0, 1.45, 0), c + Vector3(0, 1.75, 0), Vector3(3.35, 1.75, -9.8), Vector3(5.8, 1.75, -9.8), Vector3(5.8, 0.0, -9.8)], 0.1), 0.045, 12)
	m.solid_drum(0.42, 1.45, c)
	var glass := PuzzleLook.glass(Color(0.9, 0.95, 0.9, 0.14))
	var oil := StandardMaterial3D.new()
	oil.albedo_color = Color(0.86, 0.5, 0.1, 0.82)
	oil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	oil.emission_enabled = true
	oil.emission = Color("e08a20")
	oil.emission_energy_multiplier = 0.55
	oil.roughness = 0.1
	m.drum("oil", 0.3, 0.72, c + Vector3(0, 0.4, 0), 28)
	m.build(self, "Oil", {oil = oil})
	var g := Mold.new()
	g.lathe("", [Vector2(0.34, 0.4), Vector2(0.34, 1.28)], c, 28)
	(g.build(self, "OilGlass", {"": glass}).get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dial("oil", Vector3(2.45, y + 0.38, -9.76), "CAGE OIL")
	_out_strip("oil", Vector3(2.02, y, -9.611), Vector3.RIGHT, 0.28)
	m = Mold.new()
	m.block("steel_dark", Vector3(0.36, 0.09, 0.1), c + Vector3(0, 0.18, 0.358), 0.004)
	m.build(self, "LabelSeat")
	_label("CAGE OIL", c + Vector3(0, 0.18, 0.411))
	_oil_bubbles = WorldEffect._emitter(26, 1.6, Vector3(0.2, 0.02, 0.2), Vector2(0.03, 0.03), WorldEffect._dot(Color(1.0, 0.85, 0.5, 0.8), true))
	var pm: ParticleProcessMaterial = _oil_bubbles.process_material
	pm.direction = Vector3.UP
	pm.spread = 5.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.42
	pm.scale_min = 0.4
	_oil_bubbles.position = c + Vector3(0, 0.45, 0)
	_oil_bubbles.emitting = false
	add_child(_oil_bubbles)

## The night shift's tea urn, plumbed in by hand and disconnected by order.
func _urn() -> void:
	var x := tile_at(OUT.urn[0]).x
	var top := tile_at(OUT.urn[0]).y - TILE * 0.5
	var c := Vector3(x, 0.4, -9.42)
	var m := Mold.new()
	m.grime = 0.1
	# Shelf under the pipes.
	m.block("wood", Vector3(2.3, 0.05, 0.5), Vector3(x + 0.1, 0.375, -9.45), 0.01, true, &"wood")
	for s: float in [-1.0, 1.0]:
		m.block("wood", Vector3(0.06, 0.36, 0.44), Vector3(x + 0.1 + s * 1.05, 0.18, -9.45), 0.008)
	m.lathe("copper", [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.14, 0.02), Vector2(0.12, 0.05), Vector2(0.17, 0.1), Vector2(0.185, 0.2), Vector2(0.175, 0.32), Vector2(0.15, 0.36), Vector2(0.15, 0.375)], c, 30)
	m.lathe("brass", [Vector2(0.15, 0.36), Vector2(0.165, 0.365), Vector2(0.165, 0.38), Vector2(0.15, 0.385)], c, 30)
	m.tube("brass", [c + Vector3(0, 0.1, 0.17), c + Vector3(0, 0.1, 0.25), c + Vector3(0, 0.06, 0.26)], 0.012, 8)
	m.tube("brass", [c + Vector3(0, 0.1, 0.225), c + Vector3(0, 0.15, 0.225)], 0.006, 6)
	m.block("wood_dark", Vector3(0.05, 0.014, 0.014), c + Vector3(0, 0.155, 0.225), 0.004)
	for s: float in [-1.0, 1.0]:
		m.tube("brass", [c + Vector3(s * 0.18, 0.26, 0), c + Vector3(s * 0.235, 0.25, 0), c + Vector3(s * 0.235, 0.16, 0), c + Vector3(s * 0.18, 0.15, 0)], 0.009, 7)
	# The pipe down to it, joined with tape.
	m.tube("copper", _rounded([Vector3(x, top + 0.02, -9.7), Vector3(x, top - 0.08, -9.7), Vector3(x + 0.27, top - 0.08, -9.62), Vector3(x + 0.27, 0.56, -9.46), Vector3(x + 0.17, 0.56, -9.42)], 0.05), 0.03, 10)
	m.lathe("cable_yellow", [Vector2(0.031, 0), Vector2(0.038, 0.01), Vector2(0.038, 0.07), Vector2(0.031, 0.08)], Vector3(x + 0.27, 0.66, -9.49), 12)
	m.lathe("brass", [Vector2(0.028, 0), Vector2(0.09, 0), Vector2(0.09, 0.03), Vector2(0.028, 0.03)], Vector3(x, top - 0.01, -9.7), 18)
	m.build(self, "Urn")
	_lid = Node3D.new()
	_lid.name = "Lid"
	var seat := Node3D.new()
	seat.position = c + Vector3(0, 0.385, 0)
	add_child(seat)
	seat.add_child(_lid)
	var l := Mold.new()
	l.lathe("copper", [Vector2(0.158, 0), Vector2(0.15, 0.015), Vector2(0.09, 0.05), Vector2(0.02, 0.062), Vector2(0, 0.062)], Vector3.ZERO, 26)
	l.ball("wood_dark", 0.02, Vector3(0, 0.08, 0), 12)
	l.build(_lid, "Mesh")
	_boil = PuzzleSound.loop(&"boil_loop", seat, -60.0, 2.5)
	_urn_steam = _puff(18, 1.7, 0.02, 0.35, 0.26)
	_urn_steam.position = Vector3(0, 0.05, 0)
	_urn_steam.emitting = false
	seat.add_child(_urn_steam)
	# The order, and what the night shift wrote under it.
	var at_ := Mold.turned(Vector3(x - 0.66, 0.60, -9.66), 0, -6)
	var card := Mold.new()
	card.card("@urn_order", Vector2(0.52, 0.36), at_)
	card.block("wood_dark", Vector3(0.54, 0.38, 0.012), at_ * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)), 0.003)
	card.build(self, "Order")
	for i in 4:
		Shell.prop(self, "mug", Vector3(x + 0.55 + i * 0.13, 0.4, -9.45 + 0.06 * (i % 2)), i * 67.0)
	Shell.prop(self, "tin", Vector3(x + 1.12, 0.4, -9.5))

## What the shaft crew looks at: three arms that lift when all is well.
func _board() -> void:
	var c := Vector3(4.55, 2.2, -9.82)
	var m := Mold.new()
	m.block("wood_dark", Vector3(1.5, 0.78, 0.05), c, 0.012)
	m.block("brass", Vector3(1.54, 0.03, 0.06), c + Vector3(0, 0.39, 0), 0.006)
	m.block("brass", Vector3(1.54, 0.03, 0.06), c + Vector3(0, -0.39, 0), 0.006)
	m.build(self, "FlagBoard")
	var i := 0
	for row: Array in [["door", "SHAFT DOOR, 4"], ["oil", "CAGE OIL, 2"], ["tight", "NO LEAKS"]]:
		var y := c.y + 0.24 - i * 0.24
		Shell.letters(self, row[1], 0.05, Vector3(c.x + 0.16, y, c.z + 0.027), Color("e8dcb8"))
		var arm := Node3D.new()
		arm.position = Vector3(c.x - 0.6, y - 0.03, c.z + 0.05)
		add_child(arm)
		var a := Mold.new()
		a.block("paint_yellow", Vector3(0.2, 0.05, 0.012), Vector3(0.1, 0, 0), 0.003)
		a.drum("brass", 0.02, 0.016, Mold.turned(Vector3(0, 0, 0.004), 0, 90), 10)
		a.build(arm, "Arm")
		var eye := MeshInstance3D.new()
		var q := SphereMesh.new()
		q.radius = 0.028
		q.height = 0.056
		var glow := PuzzleLook.glow(Color("ffcf70"), 0.0, true)
		q.material = glow
		eye.mesh = q
		eye.position = Vector3(c.x + 0.64, y, c.z + 0.035)
		add_child(eye)
		_flags[row[0]] = {arm = arm, glow = glow, up = false}
		i += 1
	_says = Shell.letters(self, "FROZEN", 0.075, Vector3(4.25, 2.47 + 0.27, -9.655), Color("8fb6c8"))
	_says.visible = false

var _says: Label3D

func _board_says(open: bool) -> void:
	_says.visible = open
	_says.text = "OPEN"
	_says.modulate = PuzzleLook.YELLOW

func _flag(id: String, up: bool, now: bool) -> void:
	var f: Dictionary = _flags.get(id, {})
	if f.is_empty() or (f.up == up and not now):
		return
	f.up = up
	var arm: Node3D = f.arm
	var goal := PI * 0.5 if up else -0.5
	(f.glow as StandardMaterial3D).emission_energy_multiplier = 3.0 if up else 0.0
	if now:
		arm.rotation.z = goal
		return
	PuzzleSound.play(&"flap", arm.global_position, -7.0, 1.12 if up else 0.9)
	create_tween().tween_property(arm, "rotation:z", goal, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Where the night shift lived: the warmest corner of the station.
func _nest() -> void:
	Shell.prop(self, "table_mess", Vector3(3.4, 0, -4.6), 90.0, true)
	Shell.prop(self, "vance_rug", Vector3(-4.1, 0.0, -5.6), 12.0, false, 1.3)
	Shell.prop(self, "chair", Vector3(-3.9, 0, -5.9), 200.0, true)
	Shell.prop(self, "chair", Vector3(-4.95, 0, -5.6), 160.0, true)
	Shell.prop(self, "crate_wood_small", Vector3(-3.1, 0, -5.4), 15.0, true)
	Shell.strung(self, "washing_line", Vector3(-4.35, 2.55, -5.1), 8.0, 5.0)
	Shell.prop(self, "boots", Vector3(-2.85, 0, -7.15), 30.0)
	Shell.prop(self, "boots", Vector3(-5.2, 0, -6.9), -70.0)
	Shell.prop(self, "locker", Vector3(5.7, 0, -3.6), -90.0, true)
	Shell.prop(self, "locker_open", Vector3(5.7, 0, -2.3), -90.0, true)
	Shell.prop(self, "toolbox", Vector3(1.55, 0, -9.2), 25.0, true)
	Shell.prop(self, "helmet", Vector3(3.45, 0.77, -5.2), 40.0)
	Shell.prop(self, "mug", Vector3(3.2, 0.77, -4.3), 120.0)
	Shell.prop(self, "plate", Vector3(3.5, 0.77, -4.1), 0.0)
	Shell.prop(self, "poster_pump_four", Vector3(-5.995, 1.9, -3.0), 90.0)
	Shell.prop(self, "clock", Vector3(2.45, 3.75, -9.99), 0.0)
	Shell.prop(self, "barrel_teal", Vector3(-5.4, 0, -1.0), 20.0, true)
	Shell.prop(self, "barrel", Vector3(-4.75, 0, -0.75), 80.0, true)
	Shell.strung(self, "string_lights", Vector3(-5.8, 3.3, -4.7), 6.0, 5.0)
	Shell.prop(self, "workbench", Vector3(5.45, 0, -7.6), -90.0, true)
	Shell.prop(self, "barrel_group", Vector3(5.0, 0, -0.95), 20.0, true)
	Shell.prop(self, "gas_bottles", Vector3(-5.55, 0, -2.3), 80.0, true)
	Shell.prop(self, "noticeboard", Vector3(5.98, 1.75, -5.35), -90.0)
	Shell.prop(self, "poster_tidy_shaft", Vector3(-2.25, 1.8, -0.003), 180.0)
	Shell.prop(self, "poster_warm_walls", Vector3(2.25, 1.8, -0.003), 180.0)
	Shell.prop(self, "crate_stack", Vector3(-3.3, 0, -0.85), 170.0, true)
	_boards()

## Duckboards from the door to the pipes, where feet have gone for years: the plate floor is cold.
func _boards() -> void:
	var m := Mold.new()
	m.grime = 0.2
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for run: Array in [[Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.5)), 7.0, 1.1], [Mold.turned(Vector3(-2.35, 0, -8.05), -90), 4.7, 0.95]]:
		var at_: Transform3D = run[0]
		var n := int(run[1] / 0.145)
		for i in n:
			m.block("wood", Vector3(run[2] + rng.randf_range(-0.03, 0.03), 0.022, 0.108), at_ * Mold.turned(Vector3(rng.randf_range(-0.01, 0.01), 0.034, -0.07 - i * 0.145), rng.randf_range(-0.8, 0.8)), 0.005)
		for s: float in [-0.36, 0.0, 0.36]:
			m.block("wood_dark", Vector3(0.06, 0.024, run[1]), at_ * Transform3D(Basis.IDENTITY, Vector3(s * run[2], 0.012, -run[1] * 0.5)), 0.003)
	# Spare pipe, leaned where it will be wanted.
	for i in 4:
		m.tube("copper" if i % 2 else "brass", [Vector3(-2.62 - i * 0.12, 0.02, -9.5 + 0.03 * i), Vector3(-2.7 - i * 0.1, 2.1 - i * 0.22, -9.9)], 0.035 + 0.008 * (i % 2), 12)
	m.build(self, "Duckboards")

func _lights() -> void:
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(-3.1, 0.38, -5.4)
	lamp.reach = 8.0
	add_child(lamp)
	# Over the pipes, the light one works by.
	for x: float in [-1.1, 1.0]:
		var work := Shell.light(self, Vector3(x, 4.75, -8.2), Color("ffd6a0"), 5.0, 6.5, x < 0.0, "spot")
		work.angle = 42.0
		work.rotation_degrees.x = 24.0
	Shell.light(self, Vector3(3.6, 4.6, -7.6), Color("ffd6a0"), 1.7, 6.0, false)
	Shell.light(self, Vector3(3.4, 3.4, -4.4), Color("ffc78c"), 1.8, 5.0, false)
	# The cold end of the room, until it thaws.
	_cold = Shell.light(self, Vector3(3.6, 3.7, -0.9), Color("8cc4e0"), 1.5, 5.5)

## A soft puff of steam going up or out.
func _puff(count: int, life: float, from: float, speed: float, quad: float) -> GPUParticles3D:
	var p := WorldEffect._emitter(count, life, Vector3.ONE * from, Vector2(quad, quad), WorldEffect._dot(Color(0.92, 0.94, 0.96, 0.16), false))
	var pm: ParticleProcessMaterial = p.process_material
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = speed * 0.7
	pm.initial_velocity_max = speed * 1.2
	pm.damping_min = speed * 0.2
	pm.damping_max = speed * 0.5
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	WorldEffect._fade(pm, Color.WHITE, 0.15, 0.4)
	return p

func _steam_things() -> void:
	for i in 5:
		var jet := Node3D.new()
		jet.name = "Leak%d" % i
		add_child(jet)
		var p := _puff(46, 0.75, 0.015, 2.3, 0.24)
		(p.process_material as ParticleProcessMaterial).direction = Vector3.FORWARD
		(p.process_material as ParticleProcessMaterial).gravity = Vector3(0, 0.8, 0)
		p.emitting = false
		jet.add_child(p)
		_jets.append(jet)
	var hiss := Node3D.new()
	add_child(hiss)
	_hiss = PuzzleSound.loop(&"steam_loop", hiss, -60.0, 3.0)
	var through := Node3D.new()
	through.position = tile_at(Vector2i(2, 2))
	add_child(through)
	_through = PuzzleSound.loop(&"steam_low_loop", through, -30.0, 3.0)

## For pictures: name, place, yaw, pitch, what to do first, how long to wait.
func views() -> Array:
	return [
		["wall", Vector3(0.1, 0, -7.6), 0.0, 8.0, ""],
		["tempting", Vector3(1.0, 0, -7.2), -14.0, 6.0, "tempt", 2.5],
		["urn", Vector3(0.6, 0, -8.1), 5.0, -28.0, ""],
		["nest", Vector3(1.8, 0, -6.4), 62.0, -8.0, ""],
		["frost", Vector3(-0.5, 0, -4.5), -115.0, 14.0, ""],
		["thaw", Vector3(-0.8, 0, -5.5), -42.0, 12.0, "solve", 4.0],
		["done", Vector3(0, 0, -5.0), 0.0, 4.0, "", 6.0],
	]

func tempt() -> void:
	for y in H:
		for x in W:
			var sign_: String = TEMPTING[y][x]
			if sign_ != " ":
				piece(tile_name(Vector2i(x, y))).place(TURNS[KINDS[y][x]].find(sign_), true)
	_rekey()
	_on_moved(null)
