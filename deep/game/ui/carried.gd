class_name Carried extends Control
# What the players carry for a purpose, over the health: one drawing for each that is needed, and beside them how many of them
# have been found. Bright is in hand, dim with a tick is where it belongs, an outline is still to be found. There from the first
# find until all is done, quiet but for a moment after a change. The map shows the same (MapScreen).
# It keeps nothing itself: all of it is in flags, which a save has and two players share.

enum { MISSING, HELD, FITTED }

## `on`: the levels it matters on. `found`: one flag for each there is. `fitted`: the flags for having put them where they belong, in the
## same order, if that happens one by one. `over`: from this flag on nobody needs them any more.
const KINDS: Array[Dictionary] = [
	{id = &"fuse", on = [&"l2_workings"], found = [&"l2_fuse_east", &"l2_fuse_timber", &"l2_fuse_sump"],
		fitted = [&"l2_fitted_east", &"l2_fitted_timber", &"l2_fitted_sump"], over = &"l2_power"},
	{id = &"token", on = [&"heights", &"kettle"], found = [&"heights_token_arcade", &"heights_token_golf", &"heights_token_lake"],
		fitted = [], over = &"heights_paid"},
	{id = &"fork", on = [&"l3_cisterns"], found = [&"l3_fork"], fitted = [], over = &"l3_wall_open"},
	{id = &"rope", on = [&"topside"], found = [&"topside_rope"], fitted = [], over = &""},
]
## How high a drawing is, and from one to the next.
const TALL := 26.0
const STEP := 22.0
const POINTS := 22
## For so long after a change it is as bright as the health, and otherwise this bright.
const NEWS := 5.0
const QUIET := 0.65
const COIN := Color("ffd27a")
const FLARE := Color("ff6a3c")
const DARK := Color("1b1f24")

## How often anything was drawn, here or on the map: for the tests.
static var painted := 0

var player: Player

var _kind := {}
var _now: Array[int] = []
## How much each of them still stands out.
var _lit: Array[float] = []
var _news := 0.0
var _alpha := 0.0
var _begun := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)

func setup(owner_player: Player) -> void:
	player = owner_player
	Settings.changed.connect(queue_redraw.unbind(1))
	# Whoever asks what there is to do is shown this too
	player.sensed.connect(func(_p: Vector3, _d: float) -> void: _news = maxf(_news, NEWS))

# ---- what there is -----------------------------------------------------

## What matters on this level and has been begun, or {}. Before the first find there is nothing to show, and nothing is given away.
static func here() -> Dictionary:
	for kind in KINDS:
		if Game.level_id in kind.on and kind.found.any(func(id: StringName) -> bool: return bool(Game.flag(id))):
			return kind
	return {}

## How bright it is now, for what is shown along with it.
func strength() -> float:
	return _alpha

static func over(kind: Dictionary) -> bool:
	return kind.over != &"" and bool(Game.flag(kind.over))

## For each that is needed how it stands: those that are done with first, then what is in hand, then what is missing.
static func states(kind: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if not kind:
		return out
	for i: int in kind.found.size():
		var done: bool = over(kind) or not kind.fitted.is_empty() and bool(Game.flag(kind.fitted[i]))
		out.append(FITTED if done else HELD if Game.flag(kind.found[i]) else MISSING)
	out.sort()
	out.reverse()
	return out

## "2 / 3". One of a kind needs no number.
static func number(now: Array[int]) -> String:
	return "%d / %d" % [now.size() - now.count(MISSING), now.size()] if now.size() > 1 else ""

# ---- on the screen -----------------------------------------------------

func _process(delta: float) -> void:
	if not player:
		return
	var kind := here()
	var now := states(kind)
	var was := _alpha
	var moves := _lit.any(func(l: float) -> bool: return l > 0.0)
	if now != _now or kind != _kind:
		moves = true
		_lit.resize(now.size())
		for i in now.size():
			if _begun and now[i] != (_now[i] if i < _now.size() else MISSING):
				_lit[i] = 1.0
				_news = NEWS
		_kind = kind
		_now = now
	# What is there on arrival is no news
	_begun = true
	if player.controlled and not Story.in_cutscene:
		_news = maxf(_news - delta, 0.0)
		for i in _lit.size():
			_lit[i] = maxf(_lit[i] - delta / 1.6, 0.0)
	var want := 0.0
	if _kind:
		want = 1.0 if _news > 0.0 else 0.0 if over(_kind) else QUIET
	_alpha = move_toward(_alpha, want, delta * 2.5)
	visible = _alpha > 0.0 and player.alive
	# It stands still most of the time, and drawing it takes five times as long as all the rest of the corners
	if moves or _alpha != was:
		queue_redraw()

func _draw() -> void:
	if _kind:
		var big := Settings.num(&"hud_size")
		# Clear of the health, which comes and goes below it
		paint(self, _kind, _now, Vector2(64, size.y - 66 - 36 * big), big, _alpha, _lit)

# ---- the drawings ------------------------------------------------------

## How wide it is at size 1.
static func wide(now: Array[int]) -> float:
	var text := number(now)
	return now.size() * STEP + (Look.font(&"SemiBold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, POINTS).x + 8.0 if text else 0.0)

## Draw it with its lower left corner at `at`. `lit`: how much each one stands out, 0 to 1. `paper`: in ink, for the map.
static func paint(on: CanvasItem, kind: Dictionary, now: Array[int], at: Vector2, big: float, a := 1.0, lit: Array[float] = [], paper := false) -> void:
	painted += 1
	var most := 0.0
	for i in now.size():
		var stands_out := ease(lit[i], 0.6) if i < lit.size() else 0.0
		most = maxf(most, stands_out)
		var grow := 1.0 if Settings.on(&"reduce_motion") else 1.0 + 0.2 * stands_out
		on.draw_set_transform(at + Vector2((i + 0.5) * STEP, 0) * big, 0.0, Vector2.ONE * big * grow)
		var parts := _parts(kind.id)
		# Of what is missing only the outline
		for part: Array in parts.slice(0, 1) if now[i] == MISSING else parts:
			_draw_part(on, part, now[i], a, paper)
		if now[i] == FITTED:
			_tick(on, a, paper)
	var text := number(now)
	if text:
		on.draw_set_transform(at, 0.0, Vector2.ONE * big)
		var face := Look.font(&"SemiBold")
		var spot := Vector2(now.size() * STEP + 8.0, -5.0)
		if not paper:
			on.draw_string(face, spot + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, POINTS, Color(0, 0, 0, a * 0.6))
		on.draw_string(face, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, POINTS, Color(MapView.PLAN_INK if paper else Look.BONE.lerp(Look.AMBER, most), a))
	on.draw_set_transform(Vector2.ZERO)

## The parts of a drawing: [points, colour, thickness]. Thickness 0 is a filled form. The first part is its outline. Feet at the origin.
static func _parts(id: StringName) -> Array:
	if not _drawn.has(id):
		match id:
			&"fuse":
				_drawn[id] = [
					[_form([-6, -26, 6, -26, 6, -20, 4.5, -20, 4.5, -6, 6, -6, 6, 0, -6, 0, -6, -6, -4.5, -6, -4.5, -20, -6, -20]), Look.AMBER, 0.0],
					[_form([-4.5, -20, 4.5, -20, 4.5, -6, -4.5, -6]), Look.BONE, 0.0],
					[_form([0, -18.5, -1.8, -14.5, 1.8, -11.5, 0, -7.5]), DARK, 1.5]]
			&"token":
				_drawn[id] = [[_oval(10, 10), COIN, 0.0], [_oval(7, 7), DARK, 1.2], [_oval(2.6, 2.6), DARK, 0.0]]
			&"fork":
				_drawn[id] = [[_form([-6.5, -26, -3.5, -26, -3.5, -13.5, -2, -11.5, 2, -11.5, 3.5, -13.5, 3.5, -26, 6.5, -26, 6.5, -12.5, 4, -9, 1.5, -8.2,
					1.5, -3.5, 2.6, -2, 1.5, 0, -1.5, 0, -2.6, -2, -1.5, -3.5, -1.5, -8.2, -4, -9, -6.5, -12.5]), Look.BONE, 0.0]]
			&"rope":
				_drawn[id] = [[_oval(7.5, 11), COIN.lerp(Look.BONE, 0.5), 3.0], [_oval(3.2, 7), COIN.lerp(Look.BONE, 0.5), 2.2],
					[_form([-9, -16, 9, -16, 9, -10.5, -9, -10.5]), Look.AMBER, 0.0]]
			# The player's own, drawn by Vitals
			&"injector":
				_drawn[id] = [[_lean(_form([-0.9, -27, 0.9, -27, 0.9, -21, 3, -21, 3, -18.5, 5.5, -18.5, 5.5, -6, 8, -6, 8, -3.6, 2, -3.6, 2, -1.8, 5.5, -1.8, 5.5, 1,
					-5.5, 1, -5.5, -1.8, -2, -1.8, -2, -3.6, -8, -3.6, -8, -6, -5.5, -6, -5.5, -18.5, -3, -18.5, -3, -21, -0.9, -21]), 38.0), Look.BONE, 0.0],
					[_lean(_form([-3.4, -16.5, 3.4, -16.5, 3.4, -8, -3.4, -8]), 38.0), Look.AMBER, 0.0]]
			&"flare":
				_drawn[id] = [[_lean(_form([-3, -15, 3, -15, 3, 1, -3, 1]), 24.0), FLARE.darkened(0.25), 0.0],
					[_lean(_form([-3.4, -4, 3.4, -4, 3.4, -1.5, -3.4, -1.5]), 24.0), Look.BONE, 0.0],
					[_lean(_form([-3.6, -15, -5.2, -19, -2.6, -21.5, -2.8, -25, 0.6, -28, 2.2, -23.5, 5, -21, 3.8, -15]), 24.0), FLARE, 0.0],
					[_lean(_form([-1.6, -15.5, -2, -18.5, 0.4, -22.5, 2.2, -18.5, 1.8, -15.5]), 24.0), COIN, 0.0]]
	return _drawn[id]

static var _drawn := {}

static func _form(numbers: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, numbers.size(), 2):
		out.append(Vector2(numbers[i], numbers[i + 1]))
	return out

static func _lean(points: PackedVector2Array, degrees: float) -> PackedVector2Array:
	return Transform2D(deg_to_rad(degrees), Vector2(0, -TALL * 0.5)) * (Transform2D(0.0, Vector2(0, TALL * 0.5)) * points)

static func _oval(across: float, up: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 32:
		out.append(Vector2.from_angle(TAU * i / 32.0) * Vector2(across, up) - Vector2(0, TALL * 0.5))
	return out

static func _draw_part(on: CanvasItem, part: Array, state: int, a: float, paper: bool) -> void:
	var points: PackedVector2Array = part[0]
	var colour: Color = part[1]
	var thick: float = part[2]
	# A line that ends elsewhere than it begins is left open
	var closed := points.size() > 4 or thick == 0.0
	var ring := points + PackedVector2Array([points[0]]) if closed else points
	var mark := colour == DARK
	if not paper and not mark:
		on.draw_polyline(ring, Color(0, 0, 0, 0.4 * a), thick + 3.0, true)
	if state == MISSING:
		on.draw_polyline(ring, Color(MapView.PLAN_INK if paper else Look.BONE, 0.55 * a), 1.4, true)
		return
	if paper:
		colour = Color("d8d1bd") if mark else MapView.PLAN_INK if colour == Look.BONE else MapView.GOAL
	if state == FITTED and not mark:
		colour = Color(MapView.LEAD, 0.45) if paper else Look.DIM.darkened(0.25)
	colour.a *= a
	if thick == 0.0:
		on.draw_colored_polygon(points, colour)
	on.draw_polyline(ring, colour, maxf(thick, 0.8), true)

## Done with: a tick over its lower corner.
static func _tick(on: CanvasItem, a: float, paper: bool) -> void:
	var tick := _form([0.5, -6, 4, -2, 10, -11])
	if not paper:
		on.draw_polyline(tick, Color(0, 0, 0, 0.6 * a), 5.0, true)
	on.draw_polyline(tick, Color(MapView.PLAN_INK if paper else Look.BONE, a), 2.4, true)
