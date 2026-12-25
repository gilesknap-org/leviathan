class_name MapView extends Control
# The map of one level, one storey at a time: paper, the storeys, and over them names, doors, ways up and down, and where one is.

const RED := Color("b3361f")
const PLAN_INK := Color("18222e")
const LEAD := Color("2d2926")
const GOAL := Color("a8640c")
const NEAREST := 1.6
const FARTHEST := 26.0

var known: MapKnown
var storey := 0
## Metres of the level at the middle of the sheet, and dots to a metre.
var centre := Vector2.ZERO
var zoom := 8.0
## Where the player is, if on this level: {at: Vector3, yaw, patch}
var player := {}
## Where the last save was.
var saved: Variant = null
## Where the objective is.
var goal: Variant = null
## Patches that were not drawn yet when the map was last open: {patch: true}
var fresh := {}

var _paper := ColorRect.new()
var _sheets := Control.new()
var _marks := Control.new()
var _walked: ImageTexture
var _grow := 1.0
var _time := 0.0
var _storeys := []
## How far from the player, towards the objective, the known floor ends.
var _edge := 0.0

func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	for part: Control in [_paper, _sheets, _marks]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.set_anchors_preset(PRESET_FULL_RECT)
		add_child(part)
	_paper.material = ShaderMaterial.new()
	_paper.material.shader = load("res://ui/map/paper.gdshader")
	_marks.draw.connect(_draw_marks)
	resized.connect(_place)

func show_level(of: MapKnown) -> void:
	known = of
	for old in _sheets.get_children():
		old.free()
	_paper.material.set_shader_parameter(&"printed", float(known.plan.printed))
	_grow = 0.0 if fresh and not Settings.on(&"reduce_motion") else 1.0
	_tell()
	_storeys = range(known.plan.storeys.size()).filter(func(i: int) -> bool:
		return range(known.seen.size()).any(func(p: int) -> bool: return known.plan.patches[p].storey == i and known.shows(p)))
	_find_edge()
	for i in known.plan.storeys.size():
		var sheet: ColorRect = null
		if _has(i):
			sheet = _sheet(i)
		_sheets.add_child(sheet if sheet else Control.new())
	storey = clampi(storey, 0, known.plan.storeys.size() - 1)
	if not _has(storey) and storeys():
		storey = storeys()[0]
	_place()

func _sheet(i: int) -> ColorRect:
	var s: Dictionary = known.plan.storeys[i]
	var sheet := ColorRect.new()
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new()
	ink.shader = load("res://ui/map/ink.gdshader")
	var with := {shape = known.plan.picture(i, 0), marks = known.plan.picture(i, 1), walked = _walked, printed = float(known.plan.printed),
		span = Vector2(s.w, s.h) * known.plan.cell, corner = Vector2(s.x, s.z), low = float(s.low), high = float(s.high), cell = known.plan.cell}
	for key: String in with:
		ink.set_shader_parameter(key, with[key])
	sheet.material = ink
	return sheet

## Hand the shader what has been walked and found.
func _tell() -> void:
	var wide := maxi(known.seen.size(), known.found.size())
	var image := Image.create(wide, 2, false, Image.FORMAT_R8)
	for i in known.seen.size():
		if known.shows(i):
			image.set_pixel(i, 0, Color(_grow if fresh.has(i) else 1.0, 0, 0))
	for i in known.found.size():
		image.set_pixel(i, 1, Color(known.found[i], 0, 0))
	if _walked and _walked.get_width() == wide:
		_walked.update(image)
	else:
		_walked = ImageTexture.create_from_image(image)

func _process(delta: float) -> void:
	_time += delta
	if known and _grow < 1.0:
		_grow = minf(_grow + delta / 1.1, 1.0)
		_tell()
	if goal != null or player:
		_marks.queue_redraw()

# ---- moving about ------------------------------------------------------

func _has(i: int) -> bool:
	return i in _storeys

## The storeys that have anything on them, highest first.
func storeys() -> Array:
	return _storeys

## Look at the next storey up (-1) or down (1).
func step(by: int) -> bool:
	var all := storeys()
	var next := all.find(storey) + by
	if next < 0 or next >= all.size():
		return false
	storey = all[next]
	_place()
	return true

func pan(by: Vector2) -> void:
	centre += by / zoom
	var box := bounds()
	centre = centre.clamp(box.position, box.end)
	_place()

func magnify(by: float, about := size * 0.5) -> void:
	var under := centre + (about - size * 0.5) / zoom
	zoom = clampf(zoom * by, NEAREST, FARTHEST)
	centre = under - (about - size * 0.5) / zoom
	pan(Vector2.ZERO)

## What has been seen of a storey, or of all.
func bounds(of := -1) -> Rect2:
	var box := Rect2()
	for i in known.seen.size():
		if known.shows(i) and (of < 0 or known.plan.patches[i].storey == of):
			var p: Dictionary = known.plan.patches[i]
			var here := Rect2(p.at[0], p.at[2], 0, 0).grow(sqrt(p.area) * 0.6 + 1.0)
			box = here if box.size == Vector2.ZERO else box.merge(here)
	return box

## Go to the player's storey, near enough to read the names round about, and with as much of what is known as fits.
func find_player() -> void:
	if player and player.patch >= 0 and known.shows(player.patch):
		storey = known.plan.patches[player.patch].storey
	var box := bounds(storey).grow(5.0)
	zoom = clampf(minf(size.x / maxf(box.size.x, 1.0), size.y / maxf(box.size.y, 1.0)), 14.0, 22.0)
	var half := size * 0.5 / zoom
	var at := Vector2(player.at.x, player.at.z) if player else box.get_center()
	for i in 2:
		centre[i] = box.get_center()[i] if box.size[i] <= half[i] * 2.0 else clampf(at[i], box.position[i] + half[i], box.end[i] - half[i])
	_place()

func to_sheet(x: float, z: float) -> Vector2:
	return (Vector2(x, z) - centre) * zoom + size * 0.5

func _place() -> void:
	if not known:
		return
	var paper: ShaderMaterial = _paper.material
	paper.set_shader_parameter(&"corner", centre - size * 0.5 / zoom)
	paper.set_shader_parameter(&"metre", 1.0 / zoom)
	paper.set_shader_parameter(&"size", size)
	var all := storeys()
	for i in _sheets.get_child_count():
		var sheet := _sheets.get_child(i) as ColorRect
		if not sheet:
			continue
		var s: Dictionary = known.plan.storeys[i]
		sheet.position = to_sheet(s.x, s.z)
		sheet.size = Vector2(s.w, s.h) * known.plan.cell * zoom
		var off := absi(all.find(i) - all.find(storey))
		sheet.visible = off < 2
		sheet.z_index = 1 if off == 0 else 0
		sheet.material.set_shader_parameter(&"strength", 1.0 if off == 0 else 0.20)
	_marks.z_index = 2
	_marks.queue_redraw()

# ---- what lies over it -------------------------------------------------

func _hand(made: bool) -> bool:
	return not (known.plan.printed and made)

func _draw_marks() -> void:
	if not known:
		return
	_doors()
	var taken: Array[Rect2] = []
	_ways(taken)
	if player:
		taken.append(Rect2(to_sheet(player.at.x, player.at.z), Vector2.ZERO).grow(16))
	for l: Dictionary in labels():
		_name(l, taken)
	if saved != null:
		_save(saved)
	if goal != null:
		_goal(goal)
	if player:
		_me()

func _doors() -> void:
	for door: Dictionary in known.plan.doors:
		var on: bool = known.plan.patches[door.a].storey == storey or known.plan.patches[door.b].storey == storey
		if not on or known.hides(door.a) or known.hides(door.b) or not (known.shows(door.a) or known.shows(door.b)):
			continue
		var made: bool = known.plan.patches[door.a].made or known.plan.patches[door.b].made
		_marks.draw_set_transform(to_sheet(door.x, door.z), -deg_to_rad(door.yaw))
		var half: float = maxf(door.wide, 1.6) * 0.5 * zoom
		var thick := maxf(0.42 * zoom, 3.0)
		if _hand(made):
			for y: float in [-0.5, 0.5]:
				_marks.draw_line(Vector2(-half, y * thick), Vector2(half, y * thick * 0.8), Color(LEAD, 0.85), 1.6, true)
		else:
			_marks.draw_rect(Rect2(-half, -thick * 0.5, half * 2.0, thick), Color("d9d5c4"))
			_marks.draw_rect(Rect2(-half, -thick * 0.5, half * 2.0, thick), PLAN_INK, false, 1.4, true)
			_marks.draw_line(Vector2(0, -thick * 0.5), Vector2(0, thick * 0.5), PLAN_INK, 1.4, true)
	_marks.draw_set_transform(Vector2.ZERO)

func _ways(taken: Array[Rect2]) -> void:
	for way: Dictionary in known.plan.ways:
		var low: int = way.low
		var high: int = way.high
		if low >= 0 and known.hides(low) or high >= 0 and known.hides(high) or not (known.shows(low) or known.shows(high)):
			continue
		if low >= 0 and high >= 0 and known.plan.patches[low].storey == known.plan.patches[high].storey:
			continue
		var up: bool = low >= 0 and known.plan.patches[low].storey == storey
		var down: bool = high >= 0 and known.plan.patches[high].storey == storey
		# Seen from the storey one stands on only.
		if not (up and known.shows(low)) and not (down and known.shows(high)):
			continue
		var at := to_sheet(way.x, way.z)
		var tint := LEAD if _hand(known.plan.patches[low if up else high].made) else PLAN_INK
		if way.kind == 1:
			var r := maxf(0.32 * zoom, 4.5)
			for x: float in [-r, r]:
				_marks.draw_line(at + Vector2(x, -r * 1.5), at + Vector2(x, r * 1.5), tint, 1.7, true)
			for k in 4:
				var y := (k - 1.5) * r * 0.8
				_marks.draw_line(at + Vector2(-r, y), at + Vector2(r, y), tint, 1.5, true)
			at.x += r + 9.0
		else:
			var along := Vector2.UP.rotated(-deg_to_rad(way.yaw))
			var r := maxf(0.9 * zoom, 8.0)
			for k in 5:
				var tread := at + along * (k - 2) * r * 0.42
				_marks.draw_line(tread - along.orthogonal() * r * 0.7, tread + along.orthogonal() * r * 0.7, tint, 1.4, true)
			at += (along.orthogonal() * (r * 0.7 + 9.0)).abs()
		_arrow(at, -1.0 if up else 1.0, tint)
		taken.append(Rect2(to_sheet(way.x, way.z), Vector2.ZERO).expand(at).grow(12))

func _arrow(at: Vector2, way: float, tint: Color) -> void:
	_marks.draw_line(at + Vector2(0, -7 * way), at + Vector2(0, 6 * way), tint, 1.8, true)
	_marks.draw_polyline(PackedVector2Array([at + Vector2(-4.5, 1.5 * way), at + Vector2(0, 7 * way), at + Vector2(4.5, 1.5 * way)]), tint, 1.8, true)

## What is written on this storey: the name of every place entered, over the largest part of it that was seen, of every
## room seen, and of every hidden place found. {text, at, room, wide, hand, hidden}, the largest first.
func labels() -> Array:
	var best := {}
	var plan := known.plan
	# A zone that has its name in one of its rooms does not repeat it in the passage outside.
	var rooms := plan.rooms.map(func(r: Dictionary) -> String: return r.title.to_lower())
	for i in plan.patches.size():
		var p: Dictionary = plan.patches[i]
		if p.storey != storey or p.zone < 0 or p.secret >= 0 or p.named or not known.shows(i):
			continue
		var z: Dictionary = plan.zones[p.zone]
		if z.title and short(z.title, plan.title).to_lower() not in rooms and known.zones.has(z.name) and p.room > best.get(p.zone, {room = 0.0}).room:
			best[p.zone] = {room = p.room, at = p.at, wide = p.wide, text = short(z.title, plan.title), hand = _hand(p.made), hidden = false}
	for i in plan.rooms.size():
		var r: Dictionary = plan.rooms[i]
		var p: Dictionary = plan.patches[r.patches[0]]
		if p.storey == storey and r.patches.any(known.shows):
			best["room%d" % i] = {room = p.room, at = r.at, wide = r.wide, text = r.title, hand = _hand(p.made), hidden = false}
	for i in plan.secrets.size():
		if known.found[i]:
			var home := _secret_at(i)
			if home and home.storey == storey:
				best["secret%d" % i] = {room = 0.0, at = home.at, wide = 0.0, text = plan.secrets[i].title, hand = true, hidden = true}
	var list := best.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.room > b.room)
	return list

## "Station Nine, reception" is the reception on the map of Station Nine.
static func short(title: String, level: String) -> String:
	return title.trim_prefix(level + ", ") if title != level else title

func _secret_at(i: int) -> Dictionary:
	for p: Dictionary in known.plan.patches:
		if p.secret == i:
			return p
	var at: Array = known.plan.secrets[i].at
	var patch := known.plan.patch_at(Vector3(at[0], at[1], at[2]), 6.0)
	return {at = at, storey = known.plan.patches[patch].storey} if patch >= 0 else {}

func _name(l: Dictionary, taken: Array[Rect2]) -> void:
	var points := Look.play_size(13 if l.hidden else 15)
	var tint: Color = RED.darkened(0.25) if l.hidden else LEAD if l.hand else PLAN_INK
	var face := Look.font(&"SemiBold", 2)
	# Between its walls if it can be: on two lines, and a little smaller.
	var fit: float = l.wide * zoom - 22.0
	var lines := _wrap(l.text, l.wide > 0.0 and face.get_string_size(l.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > fit)
	if l.wide > 0.0 and not l.hand:
		var most := 0.0
		for line in lines:
			most = maxf(most, face.get_string_size(line.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, points).x)
		points = roundi(points * clampf(fit / maxf(most, 1.0), 0.75, 1.0))
	var high := points * 0.86
	var step_ := points * 1.36
	var wide := 0.0
	for line in lines:
		wide = maxf(wide, MapHand.width(line, high) if l.hand else face.get_string_size(line.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, points).x)
	var box := Rect2(to_sheet(l.at[0], l.at[2]) - Vector2(wide, step_ * lines.size()) * 0.5, Vector2(wide, step_ * lines.size())).grow(3)
	# Out of the way of the names before it and of the player: down, up, or further.
	var home := box.position.y
	for shift: float in [0.0, 1.0, -1.0, 1.8, -1.8, 2.8, -2.8]:
		box.position.y = home + shift * step_
		if not taken.any(func(t: Rect2) -> bool: return t.intersects(box)):
			break
	taken.append(box)
	_marks.draw_style_box(_smudge(l.hand), box.grow(5))
	for i in lines.size():
		var text := lines[i].to_upper()
		if l.hand:
			var x := box.get_center().x - MapHand.width(text, high) * 0.5
			MapHand.write(_marks, Vector2(x, box.position.y + 3 + step_ * (i + 0.8)), text, high, Color(tint, 0.92))
		else:
			var x := box.get_center().x - face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x * 0.5
			_marks.draw_string(face, Vector2(x, box.position.y + 3 + step_ * (i + 0.8)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, tint)

static func _wrap(text: String, tight: bool) -> PackedStringArray:
	var words := text.split(" ")
	if text.length() < 13 and not tight or words.size() < 2:
		return [text]
	var best := text
	var least := 999
	for cut in range(1, words.size()):
		var a := " ".join(words.slice(0, cut))
		var b := " ".join(words.slice(cut))
		if maxi(a.length(), b.length()) < least:
			least = maxi(a.length(), b.length())
			best = a + "\n" + b
	return best.split("\n")

## The paper a little cleaner under a name, so that hatching does not run through it.
func _smudge(hand: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("cfc3a8", 0.22) if hand else Color("dedaca", 0.3)
	s.set_corner_radius_all(9)
	s.shadow_color = Color(s.bg_color, 0.10)
	s.shadow_size = 7
	return s

func _me() -> void:
	var at := to_sheet(player.at.x, player.at.z)
	var here: bool = player.patch < 0 or known.plan.patches[player.patch].storey == storey
	var tint := RED if here else Color(RED, 0.4)
	var r := Look.play_size(11) * 1.0
	_marks.draw_set_transform(at, -player.yaw)
	var tip := PackedVector2Array([Vector2(0, -r * 1.35), Vector2(r * 0.85, r * 0.85), Vector2(0, r * 0.35), Vector2(-r * 0.85, r * 0.85)])
	_marks.draw_colored_polygon(tip, tint)
	tip.append(tip[0])
	_marks.draw_polyline(tip, Color("f3ead6", tint.a), 1.8, true)
	_marks.draw_set_transform(Vector2.ZERO)
	var beat := fposmod(_time, 2.4) / 2.4
	if here and not Settings.on(&"reduce_motion"):
		_marks.draw_arc(at, r * (1.5 + beat * 1.6), 0, TAU, 40, Color(RED, 0.5 * (1.0 - beat)), 2.0, true)

## A small flag where the last save was.
func _save(at: Vector3) -> void:
	var patch := known.plan.patch_at(at, 4.0)
	if patch >= 0 and known.plan.patches[patch].storey != storey:
		return
	flag(_marks, to_sheet(at.x, at.z), Look.play_size(10))

static func flag(on: CanvasItem, foot: Vector2, r: float) -> void:
	var tint := Color("2c5a73")
	on.draw_line(foot, foot - Vector2(0, r * 2.3), tint, 2.2, true)
	on.draw_colored_polygon(PackedVector2Array([foot - Vector2(0, r * 2.3), foot - Vector2(-r * 1.6, r * 1.75), foot - Vector2(0, r * 1.1)]), tint)
	on.draw_circle(foot, 2.6, tint, true, -1, true)

static func ring(on: CanvasItem, at: Vector2, r: float, tint: Color) -> void:
	on.draw_circle(at, r, Color("f3ead6", tint.a * 0.9), false, r * 0.42, true)
	on.draw_circle(at, r, tint, false, r * 0.2, true)
	on.draw_circle(at, r * 0.36, tint, true, -1, true)

func _find_edge() -> void:
	_edge = 0.0
	if goal == null:
		return
	var from := _goal_from()
	var way := (Vector2(goal.x, goal.z) - from).normalized()
	for far in range(1, 300):
		for s: Dictionary in known.plan.storeys:
			if known.shows(known.plan.patch_at(Vector3(from.x + way.x * far, s.y + 1.0, from.y + way.y * far), 6.0)):
				_edge = far

func _goal_from() -> Vector2:
	return Vector2(player.at.x, player.at.z) if player else bounds().get_center()

func _goal(at: Vector3) -> void:
	var patch := known.plan.patch_at(at, 5.0)
	var r := Look.play_size(17) as float
	var tint := GOAL
	var spot := to_sheet(at.x, at.z)
	if known.shows(patch) and Rect2(Vector2.ZERO, size).grow(-r).has_point(spot):
		var there: int = known.plan.patches[patch].storey
		ring(_marks, spot, r, tint if there == storey else Color(tint, 0.5))
		if there != storey:
			_arrow(spot + Vector2(r + 9.0, 0), -1.0 if there < storey else 1.0, tint)
		return
	# Not known: only the way it lies, at the edge of what is. Known but off the sheet: at the edge of the sheet.
	var from := centre if known.shows(patch) else _goal_from()
	var to := Vector2(at.x, at.z) - from
	if to.length() < 0.5:
		return
	var way := to.normalized()
	if not known.shows(patch):
		spot = to_sheet(from.x + way.x * (_edge + 2.5), from.y + way.y * (_edge + 2.5))
	spot = spot.clamp(Vector2(46, 46), size - Vector2(46, 46))
	# Nudged to and fro along its way, so that it is not looked over.
	var beat := 0.0 if Settings.on(&"reduce_motion") else sin(_time * 3.2) * r * 0.22
	_marks.draw_set_transform(spot + way * beat, way.angle())
	for pass_ in 2:
		for k in 2:
			var x := k * r * 0.62 - r * 0.5
			_marks.draw_polyline(PackedVector2Array([Vector2(x, -r), Vector2(x + r * 0.85, 0), Vector2(x, r)]), tint if pass_ else Color("f3ead6", 0.9), r * (0.26 if pass_ else 0.5), true)
	_marks.draw_set_transform(Vector2.ZERO)
