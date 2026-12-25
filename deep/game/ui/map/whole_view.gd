class_name WholeView extends Control
# All places on one sheet, each where it lies. The sheet is turned: its right is the south (z), its top the east (x).

# One spot of the level, where that lies under the island, how far the level is turned (degrees), and how much smaller it is drawn.
# In the order they are laid down, lowest first.
const PLACES := {
	&"l5_engine": [Vector2(0, 30), Vector2(-4, 22), 0.0, 0.42],
	&"garden": [Vector2(-9, 20), Vector2(0, 152), 0.0, 0.5],
	&"l4_fever": [Vector2(6, 20), Vector2(-4, 62), 180.0, 0.5],
	&"l3_cisterns": [Vector2(-10, 152), Vector2(27, -283), 180.0, 0.6],
	&"l2_workings": [Vector2(-16, -18), Vector2(-12, -51), 180.0, 0.6],
	&"heights": [Vector2(10, -20), Vector2(-62, 10), 90.0, 0.55],
	&"l1_station": [Vector2(0, 40), Vector2(55, 6), 45.0, 0.6],
	&"kettle": [Vector2.ZERO, Vector2(12, -68), 45.0, 0.6],
}
# The same list as in deep/tools/map/body.py.
const PARTS: Array[StringName] = [&"l1_station", &"heights", &"l2_workings", &"l3_cisterns", &"head", &"l4_fever", &"garden", &"l5_engine", &"topside"]
const SHEET := Rect2(-415, -280, 920, 560)
# So much of a level has to be walked for all of its part to be drawn.
const ENOUGH := 0.55
const FARTHEST := 9.0
## How near the sheet is when little is on it.
const CLOSE := 4.0
# The top of the island is drawn as the coast, in its own measure.
const TOPSIDE := [Vector2.ZERO, Vector2.ZERO, 0.0, 1.0]

## {level: MapKnown} of every place to show.
var known := {}
## {level: title}
var titles := {}
var here := &""
## Where the player is on that level.
var at: Variant = null
## Whether the Eye has opened. Before that nothing may look like an animal.
var revealed := false
var centre := Vector2.ZERO
var zoom := 1.0

var _paper := ColorRect.new()
var _body := ColorRect.new()
var _places := Control.new()
var _marks := Control.new()
var _corners := {}
## What each place covers, in metres of the sheet.
var _extent := {}

func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	for part: Control in [_paper, _body, _places, _marks]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(part)
	for part: Control in [_paper, _places, _marks]:
		part.set_anchors_preset(PRESET_FULL_RECT)
	_paper.material = ShaderMaterial.new()
	_paper.material.shader = load("res://ui/map/paper.gdshader")
	_paper.material.set_shader_parameter(&"printed", 0.0)
	_body.material = ShaderMaterial.new()
	_body.material.shader = load("res://ui/map/body.gdshader")
	_marks.draw.connect(_draw_marks)
	resized.connect(_place)

func show_all() -> void:
	for old in _places.get_children():
		old.free()
	_corners.clear()
	_extent.clear()
	for id: StringName in PLACES:
		if known.has(id):
			_lay(id)
	var ink: ShaderMaterial = _body.material
	for key: String in ["lines", "tone", "parts"]:
		ink.set_shader_parameter(key, load("res://ui/map/body_%s.png" % ("lines" if key == "lines" else "tone")))
	ink.set_shader_parameter(&"span", SHEET.size)
	var drawn := parts()
	ink.set_shader_parameter(&"drawn", drawn)
	ink.set_shader_parameter(&"shaded", drawn[7])
	find_all()

## How much of each part of the land is drawn, 0 to 1.
func parts() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var last := share(&"l5_engine") if revealed else 0.0
	for id in PARTS:
		var much := share(id)
		if id == &"head":
			much = 0.5 + 0.5 * maxf(share(&"topside"), share(&"l4_fever")) if revealed else 0.0
		elif not revealed:
			much = minf(much, 0.45 if id == &"l3_cisterns" else 0.8 if PARTS.find(id) < 3 else 0.0)
		out.append(maxf(much, last))
	return out

func share(id: StringName) -> float:
	return clampf(known[id].share() / ENOUGH, 0.0, 1.0) if known.has(id) else 0.0

func _lay(id: StringName) -> void:
	var of: MapKnown = known[id]
	var runs := of.plan.runs
	var box := Rect2i()
	for i in range(0, runs.size(), 4):
		if of.shows(runs[i]):
			var row := Rect2i(runs[i + 1], runs[i + 2], runs[i + 3], 1)
			box = box.merge(row) if box.size else row
	if not box.size:
		return
	box = box.grow(3)
	var image := Image.create(box.size.x, box.size.y, false, Image.FORMAT_L8)
	for i in range(0, runs.size(), 4):
		if of.shows(runs[i]):
			image.fill_rect(Rect2i(runs[i + 1] - box.position.x, runs[i + 2] - box.position.y, runs[i + 3], 1), Color.WHITE)
	var sheet := ColorRect.new()
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.size = box.size
	sheet.rotation = deg_to_rad(PLACES[id][2] - 90.0)
	sheet.material = ShaderMaterial.new()
	sheet.material.shader = load("res://ui/map/place.gdshader")
	var with := {walked = ImageTexture.create_from_image(image), span = Vector2(box.size), seed = float(_places.get_child_count()), here = float(id == here)}
	for key: String in with:
		sheet.material.set_shader_parameter(key, with[key])
	sheet.set_meta(&"level", id)
	_places.add_child(sheet)
	_corners[id] = box
	var out := Rect2(on_sheet(id, box.get_center()), Vector2.ZERO)
	for i in range(0, runs.size(), 4):
		if of.shows(runs[i]):
			out = out.expand(on_sheet(id, Vector2(runs[i + 1] + runs[i + 3] * 0.5, runs[i + 2])))
	_extent[id] = out

## Where a spot of a level lies on the sheet, in its metres.
static func on_sheet(id: StringName, spot: Vector2) -> Vector2:
	var p: Array = PLACES.get(id, TOPSIDE)
	return Vector2(p[1].y, -p[1].x) + ((spot - p[0]) * p[3]).rotated(deg_to_rad(p[2] - 90.0))

## What there is to see.
func bounds() -> Rect2:
	if revealed:
		return SHEET.grow(-4)
	var box := Rect2()
	for id: StringName in _extent:
		box = box.merge(_extent[id]) if box.has_area() else _extent[id]
	return box.grow(45)

func find_all() -> void:
	var box := bounds()
	zoom = minf(minf(size.x / box.size.x, size.y / box.size.y), CLOSE)
	centre = box.get_center()
	_place()

func pan(by: Vector2) -> void:
	var box := bounds()
	centre = (centre + by / zoom).clamp(box.position, box.end)
	_place()

func magnify(by: float, about := size * 0.5) -> void:
	var box := bounds()
	var least := minf(minf(size.x / box.size.x, size.y / box.size.y), CLOSE)
	var under := centre + (about - size * 0.5) / zoom
	zoom = clampf(zoom * by, least, FARTHEST)
	centre = under - (about - size * 0.5) / zoom
	pan(Vector2.ZERO)

func to_view(spot: Vector2) -> Vector2:
	return (spot - centre) * zoom + size * 0.5

func _place() -> void:
	var paper: ShaderMaterial = _paper.material
	paper.set_shader_parameter(&"corner", centre - size * 0.5 / zoom)
	paper.set_shader_parameter(&"metre", 1.0 / zoom)
	paper.set_shader_parameter(&"size", size)
	_body.position = to_view(SHEET.position)
	_body.size = SHEET.size * zoom
	for sheet: ColorRect in _places.get_children():
		var id: StringName = sheet.get_meta(&"level")
		sheet.position = to_view(on_sheet(id, _corners[id].position))
		sheet.scale = Vector2.ONE * PLACES[id][3] * zoom
	_marks.queue_redraw()

func _draw_marks() -> void:
	var points := Look.play_size(13)
	var high := points * 0.86
	var taken: Array[Rect2] = []
	var order := _places.get_children()
	order.reverse()
	for sheet: ColorRect in order:
		var id: StringName = sheet.get_meta(&"level")
		var text: String = titles.get(id, "")
		var box := Rect2(to_view(_extent[id].position), _extent[id].size * zoom)
		var wide := MapHand.width(text, high)
		var best := Rect2()
		# Over the place or under it, wherever no other name is.
		for y: float in [box.position.y - high * 1.1, box.end.y + high * 1.4, box.get_center().y, box.position.y - high * 2.4, box.end.y + high * 3.2]:
			best = Rect2(box.get_center().x - wide * 0.5, y - high, wide, high)
			best.position = best.position.clamp(Vector2(24, 24), (size - best.size - Vector2(24, 24)).max(Vector2(24, 24)))
			if not taken.any(func(t: Rect2) -> bool: return t.intersects(best.grow(5))):
				break
		taken.append(best)
		MapHand.write(_marks, Vector2(best.position.x, best.end.y), text, high, Color(MapView.LEAD, 0.92 if id == here else 0.72))
	if share(&"topside") > 0.0:
		MapHand.write(_marks, to_view(Vector2(146, 92)), titles.get(&"topside", ""), high, Color(MapView.LEAD, 0.92 if here == &"topside" else 0.72))
	if at != null and known.has(here):
		var spot := to_view(on_sheet(here, Vector2(at.x, at.z)))
		_marks.draw_circle(spot, 5.0, MapView.RED, true, -1, true)
		_marks.draw_circle(spot, 9.0, Color(MapView.RED, 0.6), false, 1.8, true)
