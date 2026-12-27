extends Node
# Sets a built level to rights: build.sh mend <level>. Scans it (Afloat) and writes res://levels/<id>/rests.json, which build.py
# lays over the layout at every build:
#   pieces   a kit piece, lamp or scattered stone that hung in the air: {what, from, by, tilt}  (by null: left out)
#   nodes    a pickup or log set down on what is under it: {name: {at, turn}}
#   holds    brackets, hangers, posts and ties for what is fixed or goes a long way: {kind, a, b, n, r, axis}
# What it cannot mend it prints; that is for the layout. Run it again after a build until it finds nothing new.

const NEAR := 0.6
## A thing to be picked up goes down further than that: it may hang where it was thought there was a ledge.
const REACH := 1.25
const FAR := 4.5
## Not to be stood or hung on: they are small, thin or somebody takes them away.
const SOFT: Array[String] = ["papers", "mug", "tin", "bottle", "book", "boots", "helmet", "plate", "pebbles", "fungus", "growth", "kelp", "shell_cluster", "roots", "string_lights", "washing_line", "tarp_hanging", "shroud"]

## What grows or lies about. With no ground under it, it goes; nothing is built under it and nothing holds it.
const LOOSE: Array[String] = ["papers", "pebbles", "fungus", "frond", "shell_cluster", "amber", "debris", "rock_", "stalagmite"]

var scan: Afloat
var id: String
var old := {pieces = [], nodes = {}, holds = []}
var left: Array[String] = []

func run(level_id: String) -> void:
	id = level_id
	var file := "res://levels/%s/rests.json" % id
	if FileAccess.file_exists(file):
		old = JSON.parse_string(FileAccess.get_file_as_string(file))
	var level := await Afloat.open(id, get_tree())
	scan = Afloat.new()
	var found := await scan.scan(level)
	var count := {}
	var pushed := {}
	for f in found:
		if f.volume > 0.0:
			continue        # loose rock: that is for the layout
		var it := scan.items[f.index]
		var top := _flat_node(it.node)
		var how := ""
		if top:
			if not pushed.has(top):
				pushed[top] = _push_node(top, found)
			how = pushed[top]
		else:
			how = _mend(it, f)
		count[how] = count.get(how, 0) + 1
		if how == "" and f.lead == f:
			left.append("%-5s %-50s %s gap %.2f over %s  %s x%d" % [f.why, f.name, f.at.snapped(Vector3.ONE * 0.1), f.gap, f.over, f.note, f.count])
	for l in left:
		print("LEFT ", l)
	print("MEND %s: %d found, %s" % [id, found.size(), count])
	var out := FileAccess.open(file, FileAccess.WRITE)
	out.store_string(_neat())
	out.close()
	scan.free_space()
	level.queue_free()

func _neat() -> String:
	var lines: Array[String] = []
	for key in ["pieces", "holds"]:
		lines.append("\"%s\": [\n%s\n]" % [key, ",\n".join(old[key].map(func(e: Dictionary) -> String: return JSON.stringify(e)))])
	lines.append("\"nodes\": {\n%s\n}" % ",\n".join(old.nodes.keys().map(func(k: String) -> String: return "\"%s\": %s" % [k, JSON.stringify(old.nodes[k])])))
	return "{\n" + ",\n".join(lines) + "\n}\n"

func _mend(it: Afloat.Item, f: Dictionary) -> String:
	var node := it.node
	if f.why == "open":
		if node.get_parent().name != "Geo" or String(node.name).begins_with("Cable"):
			return ""
		return _finish_duct(it, f.end) if it.name.begins_with("duct") else _finish(it, f.end)
	if node is Pickup or node is LogEntry:
		return _set_down_node(it, f.gap) if node.get_parent().name == "Play" else ""
	if node.get_parent() is GrapplePoint:
		return _hang_hook(it, node.get_parent())
	if node is LightFixture:
		if not node.get_parent().name == "Lights":
			return ""
		if it.rule == &"stand":
			return _set_down(it, "light:" + (node as LightFixture).kind, node.position)
		return _hang_lamp(it)
	if node is MultiMeshInstance3D and node.get_parent().name == "Geo":
		var at := (it.parts[0][1] as Transform3D).origin
		if it.small:
			return _set_down(it, "scatter:" + it.name, at)
		if it.rule == &"stand":
			return _set_down(it, it.name, at)
		if LOOSE.any(func(s: String) -> bool: return it.name.begins_with(s)) and not it.name.begins_with("fungus_shelf"):
			return _set_down(it, it.name, at)
		if it.rule == &"line":
			return _tie(it)
		if it.long:
			return _hang(it)
		if it.name.begins_with("station_block") or it.name.begins_with("radio_mast"):
			return _shore(it)
		return _push_back(it, at)
	if node is MeshInstance3D and node.get_parent().name == "Geo":
		if it.rule == &"line":
			return _tie(it)
		if String(node.name).begins_with("Pipe"):
			return _brace(it) if it.box.size.length() > 1.2 else "rides"
		if String(node.name).begins_with("Sign"):
			return _back_sign(it)
	return ""

# ---- Setting down ----------------------------------------------------------------------------

## What is under (or over) a point: the first surface that will carry something. `a` to `b`.
func _surface(it: Afloat.Item, a: Vector3, b: Vector3, any := false) -> Dictionary:
	var skip: Array[RID] = [it.body]
	for turn in 8:
		scan._ray.from = a
		scan._ray.to = b
		scan._ray.exclude = skip
		var hit := scan.cast()
		if not hit:
			return {}
		var other := scan.items[scan._by_body[hit.rid]]
		var soft := other.node is Pickup or other.node is LogEntry or other.rule == &"line" or other.node == it.node and not other.node is MultiMeshInstance3D \
			or SOFT.any(func(s: String) -> bool: return other.name.begins_with(s)) or other.small
		if not soft and (any or other.held):
			hit.other = other
			return hit
		skip.append(hit.rid)
	return {}

## Gaps under its feet, and where the ground is there.
func _feet(it: Afloat.Item) -> Array:
	var low := it.box.position.y + clampf(it.box.size.y * 0.12, 0.012, 0.12)
	var feet: Array = []
	var spots := {}
	var down := REACH if it.node is Pickup or it.node is LogEntry else NEAR
	for part: Array in it.parts:
		for p in (part[0] as Afloat.Geom).points:
			var w: Vector3 = part[1] * p
			if w.y > low:
				continue
			var key := Vector2i((Vector2(w.x, w.z) * 12.0).round())
			if not spots.has(key) or spots[key].y > w.y:
				spots[key] = w
	for w: Vector3 in spots.values():
		var hit := _surface(it, w + Vector3.UP * minf(0.35, maxf(it.box.size.y * 0.7, 0.12)), w + Vector3.DOWN * down)
		if hit:
			feet.append([w.y - hit.position.y, hit.position, hit.other.name.begins_with("Rock/")])
	return [feet, spots.size()]

## How far down it goes to lie well, and how it leans: [drop, tilt basis] or nothing.
func _rest(it: Afloat.Item) -> Array:
	var found := _feet(it)
	var feet: Array = found[0]
	if feet.size() < maxi(1, int(found[1] * 0.4)):
		return []
	var rock := 0
	var least := INF
	var mean := Vector3.ZERO
	for g: Array in feet:
		least = minf(least, g[0])
		mean += g[1]
		rock += int(g[2])
	mean /= feet.size()
	var lean := Basis.IDENTITY
	var on_rock := rock * 2 > feet.size()
	var wide := maxf(it.box.size.x, it.box.size.z)
	if on_rock and wide < 1.3 and it.box.size.y < 0.9 and feet.size() >= 4:
		# Plane through the ground under it: y = a x + b z
		var xx := 0.0; var zz := 0.0; var xz := 0.0; var xy := 0.0; var zy := 0.0
		for g: Array in feet:
			var d: Vector3 = g[1] - mean
			xx += d.x * d.x; zz += d.z * d.z; xz += d.x * d.z; xy += d.x * d.y; zy += d.z * d.y
		var det := xx * zz - xz * xz
		if det > 1e-7:
			var up := Vector3(-(xy * zz - zy * xz) / det, 1.0, -(zy * xx - xy * xz) / det).normalized()
			var angle := minf(Vector3.UP.angle_to(up), deg_to_rad(28.0))
			if angle > 0.02:
				lean = Basis(Vector3.UP.cross(up).normalized(), angle)
	# Where the feet come after leaning about its own foot, against the plane; then down until most of them are in the ground
	var foot := Vector3(it.middle.x, it.box.position.y, it.middle.z)
	var gaps: Array[float] = []
	for g: Array in feet:
		var w := Vector3(g[1].x, g[1].y + g[0], g[1].z)
		gaps.append((foot + lean * (w - foot)).y - g[1].y)
	gaps.sort()
	var sink := clampf(0.14 * it.box.size.y, 0.006, 0.22) if on_rock else 0.004
	return [minf(gaps[gaps.size() * 3 / 4], gaps[0] + sink) if on_rock else gaps[0] + sink, lean, foot]

## Half over the edge of a table: how far it goes to lie on it, not further than it must.
func _slide(it: Afloat.Item) -> Vector3:
	var feet: Array[Vector3] = []
	for part: Array in it.parts:
		var points := (part[0] as Afloat.Geom).points
		for k in range(0, points.size(), maxi(1, points.size() / 60)):
			var w: Vector3 = part[1] * points[k]
			if w.y < it.box.position.y + 0.02:
				feet.append(w)
	for far: float in [0.08, 0.16, 0.24, 0.32, 0.42]:
		for k in 16:
			var by := Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * far
			var on := 0
			for w in feet:
				var hit := _surface(it, w + by + Vector3.UP * 0.03, w + by + Vector3.DOWN * 0.04)
				on += int(not hit.is_empty())
			if on >= feet.size() * 0.95:
				return by
	return Vector3.ZERO

## What it lies on is itself not standing yet: that first, and this in the next round.
func _waits(it: Afloat.Item) -> bool:
	for k in 5:
		var out := Vector3(sin(TAU * k / 4.0), 0, cos(TAU * k / 4.0)) * (0.0 if k == 4 else 0.3)
		var low := Vector3(it.middle.x, it.box.position.y, it.middle.z) + out * it.box.size
		scan._ray.from = low + Vector3.UP * 0.05
		scan._ray.to = low + Vector3.DOWN * NEAR
		scan._ray.exclude = [it.body]
		var hit := scan.cast()
		if hit:
			var under := scan.items[scan._by_body[hit.rid]]
			if not under.held and under.box.size.length() > 0.5 and under.box.size.length() > it.box.size.length():
				return true
	return false

func _set_down(it: Afloat.Item, what: String, at: Vector3) -> String:
	if _waits(it):
		return "waits"
	var loose := LOOSE.any(func(s: String) -> bool: return it.name.begins_with(s))
	if it.why == "tips" and it.box.size.length() < 1.5:
		var by := _slide(it)
		if by:
			_note(what, at, by, Basis.IDENTITY)
			return "moved on to it"
	var rest := _rest(it)
	if not rest or absf(rest[0]) > (0.15 if it.box.size.y > 1.5 else NEAR) or it.why == "tips" and it.box.size.y > 1.5:
		if it.box.size.length() > 1.5 and not loose:
			return _shore(it)
		if loose or what.begins_with("scatter:"):
			_note(what, at, null, Basis.IDENTITY)
			return "taken out"
		return ""
	var lean: Basis = rest[1]
	var by: Vector3 = rest[2] + lean * (at - rest[2]) - at + Vector3.DOWN * rest[0]
	if by.length() < 0.0015 and lean.is_equal_approx(Basis.IDENTITY):
		return ""
	_note(what, at, by, lean)
	return "set down"

## It stands on some of its feet only, or the ground falls away under it: something is put under the others.
func _shore(it: Afloat.Item) -> String:
	var low := it.box.position.y + clampf(it.box.size.y * 0.05, 0.02, 0.3)
	var legs: Array[Vector3] = []
	var done := 0
	for part: Array in it.parts:
		for p in (part[0] as Afloat.Geom).points:
			var w: Vector3 = part[1] * p
			if w.y > low or legs.any(func(q: Vector3) -> bool: return Vector2(q.x - w.x, q.z - w.z).length() < 0.45):
				continue
			legs.append(w)
	if legs.size() > 24:
		var some: Array[Vector3] = []
		for k in 8:
			some.append(legs[k * legs.size() / 8])
		legs = some
	var c := it.box.get_center()
	for w in legs:
		var to := (c - w) * Vector3(1, 0, 1)
		var a := w + to.normalized() * minf(0.09, to.length())
		var hit := _surface(it, a + Vector3.UP * 0.05, a + Vector3.DOWN * 3.0, true)
		if hit and a.y - hit.position.y > 0.02:
			_hold("leg", a, hit.position, hit.normal, 0.09)
			old.holds[-1].mat = "wood_dark" if "timber" in it.name else "concrete"
			done += 1
	return "shored up" if done else ""

func _note(what: String, at: Vector3, by: Variant, lean: Basis) -> void:
	var entry := {}
	for e: Dictionary in old.pieces:
		if e.what == what and e.by != null and (_v(e.from) + _v(e.by)).distance_to(at) < 0.012:
			entry = e
			break
	if not entry:
		entry = {what = what, from = _a(at), by = [0.0, 0.0, 0.0]}
		old.pieces.append(entry)
	if by == null:
		entry.by = null
		return
	entry.by = _a(_v(entry.by) + (by as Vector3))
	if not lean.is_equal_approx(Basis.IDENTITY):
		var before := Basis(_v(entry.tilt[0]), _v(entry.tilt[1]), _v(entry.tilt[2])) if entry.has("tilt") else Basis.IDENTITY
		var now := lean * before
		entry.tilt = [_a(now.x, 0.0001), _a(now.y, 0.0001), _a(now.z, 0.0001)]

func _set_down_node(it: Afloat.Item, gap: float) -> String:
	var node := it.node
	if _waits(it):
		return "waits"
	if it.why == "tips":
		var by := _slide(it)
		if by:
			old.nodes[String(node.name)] = {at = _a(node.position + by), turn = _a(node.rotation * 180.0 / PI, 0.01)}
			return "moved on to it"
	var rest := _rest(it)
	# Much further than to what is under its middle: it lies half over an edge, and that is for the layout
	if not rest or absf(rest[0]) > REACH or gap < NEAR and rest[0] > gap + 0.3:
		return ""
	var lean: Basis = rest[1]
	var at: Vector3 = rest[2] + lean * (node.position - rest[2]) + Vector3.DOWN * rest[0]
	var turn := (lean * node.basis.orthonormalized()).get_euler()
	old.nodes[String(node.name)] = {at = _a(at), turn = _a(turn * 180.0 / PI, 0.01)}
	return "set down"

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _a(v: Vector3, step := 0.001) -> Array:
	return [snappedf(v.x, step), snappedf(v.y, step), snappedf(v.z, step)]

# ---- Fixing ----------------------------------------------------------------------------------

func _hold(kind: String, a: Vector3, b: Vector3, n: Vector3, r := 0.01, axis := Vector3.ZERO) -> void:
	for h: Dictionary in old.holds:
		if h.kind == kind and _v(h.a).distance_to(a) < 0.12:
			return
	old.holds.append({kind = kind, a = _a(a), b = _a(b), n = _a(n), r = snappedf(r, 0.001), axis = _a(axis)})

## Signs, posters, clocks: back against the wall behind them, or hung from what is over them.
func _push_back(it: Afloat.Item, at: Vector3) -> String:
	var xf: Transform3D = it.parts[0][1]
	var least := _behind(it, xf, xf.basis.z.normalized())
	if least < NEAR:
		_note(it.name, at, xf.basis.z.normalized() * (least + 0.002), Basis.IDENTITY)
		return "put on the wall"
	return _hang(it)

## Things of play that hang flat on a wall or lie on a table, a hand's breadth off it.
const FLAT: Array[String] = ["PaperNote", "FairyLights", "Darts", "Scoreboard", "KettleExit"]

func _flat_node(node: Node) -> Node3D:
	while node and node.get_parent() and node.get_parent().name != "Play":
		node = node.get_parent()
	var type: Script = node.get_script() if node else null
	return node if type and String(type.get_global_name()) in FLAT else null

func _push_node(top: Node3D, found: Array[Dictionary]) -> String:
	var best := 0.25
	var way := Vector3.ZERO
	for d: Vector3 in [top.global_basis.z.normalized(), Vector3.DOWN, -top.global_basis.z.normalized()]:
		var least := INF
		for f in found:
			var it := scan.items[f.index]
			if not top.is_ancestor_of(it.node):
				continue
			for part: Array in it.parts:
				var points := (part[0] as Afloat.Geom).points
				for k in range(0, points.size(), maxi(1, points.size() / 40)):
					var w: Vector3 = part[1] * points[k]
					var hit := _surface(it, w, w + d * 0.25)
					if hit and not top.is_ancestor_of(hit.other.node):
						least = minf(least, w.distance_to(hit.position))
		if least < best - 0.01:
			best = least
			way = d
	if not way:
		return ""
	_note("node", top.position, way * (best + 0.001), Basis.IDENTITY)
	return "put on the wall"

## How far its back is from the wall behind it.
func _behind(it: Afloat.Item, xf: Transform3D, back: Vector3) -> float:
	if absf(back.y) > 0.3:
		return INF
	var deep := -INF
	for p in (it.parts[0][0] as Afloat.Geom).points:
		deep = maxf(deep, back.dot(xf * p))
	var least := INF
	for p in (it.parts[0][0] as Afloat.Geom).points:
		var w := xf * p
		if back.dot(w) > deep - 0.012:
			var hit := _surface(it, w - back * 0.03, w + back * NEAR)
			if hit:
				least = minf(least, back.dot(hit.position - w))
	return least

## Two rods up to whatever is over it, or two posts to the ground.
func _hang(it: Afloat.Item) -> String:
	var xf: Transform3D = it.parts[0][1]
	var g: Afloat.Geom = it.parts[0][0]
	var side := xf.basis.x.normalized()
	var wide := g.box.size.x * xf.basis.x.length() * 0.5
	var c := it.box.get_center()
	if it.node is MeshInstance3D:
		var ends := Afloat._ends(g, xf)
		side = ((ends[1] - ends[0]) * Vector3(1, 0, 1)).normalized()
		wide = Vector2(it.box.size.x, it.box.size.z).length() * 0.5
	var done := 0
	for dir: float in [1.0, -1.0]:
		for s: float in [-0.8, 0.8]:
			var a := c + side * wide * s
			a.y = it.box.end.y - 0.02 if dir > 0.0 else it.box.position.y + 0.02
			var hit := _surface(it, a, a + Vector3.UP * dir * FAR)
			if hit:
				_hold("rod" if dir > 0.0 else "post", a, hit.position, hit.normal, 0.012)
				done += 1
		if done:
			return "hung" if dir > 0.0 else "put on posts"
	return ""

func _back_sign(it: Afloat.Item) -> String:
	# The board and its picture are two pieces of one mesh: the thicker one is held
	if it.box.size[it.box.size.min_axis_index()] < 0.004 and absf(it.box.size.x) * absf(it.box.size.z) < 1e-4:
		return "rides"
	var points := (it.parts[0][0] as Afloat.Geom).points
	var xf: Transform3D = it.parts[0][1]
	var c := it.box.get_center()
	var best := {}
	for k in 4:
		var d := Vector3.BACK.rotated(Vector3.UP, PI * 0.5 * k)
		if it.box.size[d.abs().max_axis_index()] > 0.08:
			continue
		var hit := _surface(it, c, c + d * NEAR)
		if hit and (not best or hit.position.distance_to(c) < best.position.distance_to(c)):
			best = hit
			best.dir = d
	if not best:
		return _hang(it)
	var up := (it.box.size.y * 0.5) * 0.7
	var side := (best.dir as Vector3).cross(Vector3.UP)
	var wide := it.box.size[side.abs().max_axis_index()] * 0.5 * 0.8
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var a := c + side * wide * sx + Vector3.UP * up * sy
			var hit := _surface(it, a, a + (best.dir as Vector3) * NEAR)
			if hit:
				_hold("rod", a, hit.position, hit.normal, 0.012)
	return "put on the wall"

## A lamp on nothing: a flex to the ceiling, or an arm to the nearest wall.
func _hang_lamp(it: Afloat.Item) -> String:
	var node := it.node
	var a := node.global_position
	if (node as LightFixture).kind in ["caged", "tube"]:
		var hit := _surface(it, a, a + Vector3.UP * 9.0)
		var arm := _nearest(it, a, 2.2, 0.0)
		if hit and (not arm or hit.position.distance_to(a) < arm.position.distance_to(a) * 1.8 or a.distance_to(hit.position) < 1.0):
			_hold("flex", a, hit.position, hit.normal, 0.009)
			return "hung"
		if arm:
			_hold("arm", a + Vector3.UP * 0.01, arm.position, arm.normal, 0.018)
			return "put on an arm"
		return ""
	var back := node.global_basis.z.normalized()
	var least := _behind(it, it.parts[0][1], back)
	if least < NEAR:
		_note("light:" + (node as LightFixture).kind, node.position, back * (least + 0.002), Basis.IDENTITY)
		return "put on the wall"
	var side := _nearest(it, a, 1.5, 0.0)
	if side:
		_hold("arm", a, side.position, side.normal, 0.014)
		return "put on an arm"
	return ""

## A ring for the grapple: on a bracket if a wall is near, or else on a long wire from whatever is over it.
func _hang_hook(it: Afloat.Item, hook: Node3D) -> String:
	var a := hook.global_position
	var up := _surface(it, a, a + Vector3.UP * 60.0)
	var side := _nearest(it, a, 3.0, 0.0)
	if side and (not up or a.distance_to(side.position) * 2.0 < a.distance_to(up.position)):
		# From its rim, whichever way it faces
		var to := a.direction_to(side.position)
		var rim := to - to.project(hook.global_basis.z.normalized())
		var from := a + (rim.normalized() if rim.length() > 0.4 else Vector3.UP) * 0.165
		var there := _surface(it, from, from + to * 4.0)
		if there:
			_hold("arm", from, there.position, there.normal, 0.024)
			return "put on an arm"
	if up:
		_hold("rod", a + Vector3.UP * 0.165, up.position, up.normal, 0.022)
		old.holds[-1].mat = "rope"
		return "hung"
	return ""

## The nearest thing to be fixed to, to the side or above. down: how much worse the floor is, 0 for not at all to be used.
func _nearest(it: Afloat.Item, a: Vector3, far: float, down := 1.8, not_along := Vector3.ZERO) -> Dictionary:
	var best := {}
	var least := INF
	for lift: float in [1.0, 0.7, 0.0, -0.7, -1.0]:
		var ring := 1 if absf(lift) == 1.0 else 12
		for k in ring:
			var d := (Vector3(sin(TAU * k / ring), 0, cos(TAU * k / ring)) * sqrt(1.0 - lift * lift) + Vector3.UP * lift).normalized()
			if lift < -0.1 and down <= 0.0 or not_along and absf(d.dot(not_along)) > 0.5:
				continue
			var hit := _surface(it, a, a + d * far)
			if not hit:
				continue
			var cost: float = a.distance_to(hit.position) * (down if lift < -0.1 else 1.0) * (1.25 if lift == 0.7 else 1.0)
			# Straight on to the surface looks right; along it does not
			cost *= 1.0 + 0.8 * (1.0 - absf(d.dot(hit.normal)))
			if cost < least:
				least = cost
				best = hit
	return best

func _tie(it: Afloat.Item) -> String:
	var strung := it.node is MultiMeshInstance3D
	var r := 0.008 if strung else 0.022 if String(it.node.name).begins_with("Cable") else 0.006
	var done := 0
	var ends := Afloat.ends_of(it)
	for e in 2:
		var end: Vector3 = ends[e]
		var free := true
		for t: Array in it.touching:
			if scan.items[t[1]].held and (t[0] as Vector3).distance_to(end) < (0.3 if strung else 0.12):
				free = false
		if not free:
			continue
		var hit := _nearest(it, end, 2.6, 2.2)
		if not hit and r < 0.02:        # a string: up to the roof, then
			hit = _surface(it, end, end + Vector3.UP * 15.0)
		if not hit:
			return ""
		_hold("tie", end, hit.position, hit.normal, r)
		done += 1
	return "tied" if done else ""

## The end of a pipe: on into what is ahead, round a bend into what is near, or closed.
func _finish(it: Afloat.Item, end: Dictionary) -> String:
	var a: Vector3 = end.at
	var out: Vector3 = end.out
	var r: float = end.r
	var mat := _stuff(it, a)
	var ahead := _surface(it, a - out * 0.05, a + out * 1.6)
	if ahead and ahead.other.rule == &"ground" and absf(out.dot(ahead.normal)) > 0.4:
		_run(a, ahead.position, ahead.normal, r, out, mat)
		return "run on"
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var best := {}
	var least := 2.6
	for more: float in [0.0, 0.3, 0.7]:
		var c := a + out * (r * 3.0 + more)
		if _surface(it, a, c + out * r * 1.5):
			break
		for k in 8:
			var d := side.rotated(out, TAU * k / 8.0)
			var hit := _surface(it, c, c + d * 3.0)
			# Into the rock or a room, never into another pipe
			if not hit or hit.other.rule != &"ground" or absf(d.dot(hit.normal)) < 0.6 or hit.position.distance_to(c) < r * 2.0:
				continue
			var cost: float = hit.position.distance_to(c) + more * 0.5 + (0.0 if absf(d.y) < 0.3 or absf(d.y) > 0.95 else 0.4)
			if cost < least:
				least = cost
				best = hit
	if best:
		_run(a, best.position, best.normal, r, out, mat)
		return "bent into the wall"
	_run(a, a, out, r, out, mat)
	return "closed"

func _run(a: Vector3, b: Vector3, n: Vector3, r: float, axis: Vector3, mat: String) -> void:
	for h: Dictionary in old.holds:
		if h.kind == "run" and _v(h.a).distance_to(a) < 0.05:
			return
	old.holds.append({kind = "run", a = _a(a), b = _a(b), n = _a(n), r = snappedf(r, 0.001), axis = _a(axis), mat = mat})

## What the mesh is made of there.
func _stuff(it: Afloat.Item, at: Vector3) -> String:
	var node := it.node as MeshInstance3D
	var best := "steel"
	var least := 0.05
	if node:
		var here := node.global_transform.affine_inverse() * at
		for k in node.mesh.get_surface_count():
			for p: Vector3 in node.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				if p.distance_to(here) < least:
					least = p.distance_to(here)
					best = node.get_active_material(k).resource_path.get_file().get_basename()
	return best

## The end of a duct: on into the wall ahead, or a grille over it.
func _finish_duct(it: Afloat.Item, end: Dictionary) -> String:
	var xf: Transform3D = it.parts[0][1]
	var g: Afloat.Geom = it.parts[0][0]
	var axis := g.box.get_longest_axis_index()
	var across := xf.basis[0 if axis == 2 else 2]
	var size := Vector2(g.box.size[0 if axis == 2 else 2] * across.length(), g.box.size.y * xf.basis.y.length())
	var hit := _surface(it, end.at - end.out * 0.05, end.at + end.out * 2.5)
	var b: Vector3 = hit.position if hit and absf(hit.normal.dot(end.out)) > 0.6 else end.at
	for h: Dictionary in old.holds:
		if h.kind == "duct" and _v(h.a).distance_to(end.at) < 0.1:
			return ""
	old.holds.append({kind = "duct", a = _a(end.at), b = _a(b), n = _a(xf.basis.y.normalized()), r = 0.0, axis = _a(end.out), size = [size.x, size.y]})
	return "run on" if b != end.at else "closed"

## Clamps along a pipe, wherever it is furthest from the last one.
func _brace(it: Afloat.Item) -> String:
	var g: Afloat.Geom = it.parts[0][0]
	var xf: Transform3D = it.parts[0][1]
	var at := PackedVector3Array()
	for t: Array in it.touching:
		if scan.items[t[1]].held:
			at.append(t[0])
	var length := it.box.size.length()
	var thick := Afloat.thickness(g, xf, length)
	var limit := Afloat.carries(thick)
	var bad := PackedVector3Array()
	var done := 0
	for turn in 24:
		var tried := at.duplicate()
		tried.append_array(bad)
		var far: Dictionary = Afloat._reach(it.shown if it.shown else Afloat._points(g, xf), tried) if tried else {dist = INF, at = Afloat._ends(g, xf)[0]}
		if far.dist <= limit:
			break
		var spot: Vector3 = far.at
		# The middle of the pipe there, and the way it runs
		var near := PackedVector3Array()
		for p in g.points:
			var w := xf * p
			if w.distance_to(spot) < maxf(thick * 2.6, 0.3):
				near.append(w)
		var c := Vector3.ZERO
		for w in near:
			c += w
		c /= near.size()
		var axis := _axis(near, c)
		var hit := _nearest(it, c, FAR, 1.7, axis)
		if not hit:
			bad.append(spot)
			continue
		_hold("clamp", c, hit.position, hit.normal, thick * 0.5, axis)
		at.append(spot)
		done += 1
	if not done:
		return ""
	if bad:
		left.append("part  %s has no hold near %s" % [it.name, bad[0].snapped(Vector3.ONE * 0.1)])
	return "clamped"

static func _axis(points: PackedVector3Array, c: Vector3) -> Vector3:
	var best := Vector3.RIGHT
	var most := -1.0
	for d: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1, 1, 0), Vector3(1, -1, 0), Vector3(0, 1, 1), Vector3(0, 1, -1), Vector3(1, 0, 1), Vector3(1, 0, -1)]:
		var v := d.normalized()
		for turn in 6:
			var sum := Vector3.ZERO
			for p in points:
				sum += (p - c) * v.dot(p - c)
			if sum.length() > 1e-9:
				v = sum.normalized()
		var spread := 0.0
		for p in points:
			spread += pow(v.dot(p - c), 2)
		if spread > most:
			most = spread
			best = v
	return best
