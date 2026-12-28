class_name MapScreen extends SheetScreen
# The map of the level one is on.

var _key := Control.new()
var _map := MapView.new()

func _build() -> void:
	var level := Game.level as Level
	var walk := level.walked
	walk.refresh()
	_map.fresh = walk.fresh()
	var at := level.player.global_position
	_map.player = {at = at, yaw = level.player.view.yaw, patch = walk.known.plan.patch_at(at)}
	_map.saved = _last_save()
	_map.goal = _goal(at)
	_lay(_map)
	_map.show_level(walk.known)
	_key.set_anchors_preset(PRESET_FULL_RECT)
	_key.mouse_filter = MOUSE_FILTER_IGNORE
	_key.draw.connect(_draw_key)
	# With two the game goes on behind the map
	Game.flag_changed.connect(_key.queue_redraw.unbind(2))
	_map.add_child(_key)
	_key.z_index = 3
	# The sheet has its size only now.
	_find.call_deferred()

func _on_device() -> void:
	footer = _zoom_keys() + ("{floor_up} {floor_down} Floor   " if _map.known and _map.storeys().size() > 1 else "") + "{map_find} Find me   {ui_cancel} Back"
	super()

func _find() -> void:
	_map.find_player()
	_key.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	for way: int in [-1, 1]:
		if event.is_action_pressed(&"floor_up" if way < 0 else &"floor_down"):
			get_viewport().set_input_as_handled()
			Sfx.play(&"ui_move" if _map.step(way) else &"ui_deny")
			_key.queue_redraw()
			return
	super(event)

static func _last_save() -> Variant:
	for c: Checkpoint in Game.get_tree().get_nodes_in_group(&"checkpoint"):
		if Game.checkpoint_id and c.save_key() == Game.checkpoint_id:
			return c.spawn_transform().origin
	return null

## The nearest marker of the objective, as the player's own sense finds it.
static func _goal(from: Vector3) -> Variant:
	var best: Variant = null
	for m: ObjectiveMarker in Game.get_tree().get_nodes_in_group(&"objective"):
		if m.active and (best == null or from.distance_to(m.global_position) < from.distance_to(best)):
			best = m.global_position
	return best

## In the corner of the sheet: what the marks mean. At its edge: which floor this is.
func _draw_key() -> void:
	var points := Look.play_size(17)
	var face := Look.font(&"SemiBold")
	var rows: Array[String] = []
	if Game.objective:
		rows.append(Game.objective)
	if _map.saved != null:
		rows.append("Last save")
	var room := minf(_key.size.x * 0.36, 34.0 * points)
	var high := 0.0
	var wide := 0.0
	var sizes: Array[Vector2] = []
	for text in rows:
		var s := face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, points)
		sizes.append(s)
		high += s.y + points * 0.55
		wide = maxf(wide, s.x)
	var pad := points * 0.9
	# What they carry for a purpose, as over the health: without words
	var things := Carried.here()
	if things and Carried.over(things):
		things = {}
	var found := Carried.states(things)
	var big := points * 1.4 / Carried.TALL
	if things:
		high += points * 1.95
		wide = maxf(wide, Carried.wide(found) * big - pad * 2.0)
	if rows or things:
		var corner := Vector2(22, _key.size.y - 22 - high - pad)
		_key.draw_rect(Rect2(corner, Vector2(wide + pad * 3.6, high + pad)), Color("d8d1bd", 0.93))
		_key.draw_rect(Rect2(corner, Vector2(wide + pad * 3.6, high + pad)), Color(MapView.LEAD, 0.45), false, 1.5)
		var y := corner.y + pad * 0.8
		for i in rows.size():
			var mark := Vector2(corner.x + pad * 1.3, y + points * 0.72)
			if rows[i] == Game.objective:
				MapView.ring(_key, mark, points * 0.48, MapView.GOAL)
			else:
				MapView.flag(_key, mark + Vector2(-points * 0.2, points * 0.6), points * 0.52)
			_key.draw_multiline_string(face, Vector2(corner.x + pad * 2.6, y + face.get_ascent(points)), rows[i], HORIZONTAL_ALIGNMENT_LEFT, room, points, -1, MapView.PLAN_INK)
			y += sizes[i].y + points * 0.55
		if things:
			Carried.paint(_key, things, found, Vector2(corner.x + pad * 0.8, y + points * 1.4), big, 1.0, [], true)
	var all := _map.storeys()
	if all.size() < 2:
		return
	var home: int = _map.player.patch
	var gap := points * 0.95
	for i in all.size():
		var at := Vector2(_key.size.x - 34 - points * 1.8, _key.size.y * 0.5 + (i - (all.size() - 1) * 0.5) * gap)
		var lit: bool = all[i] == _map.storey
		_key.draw_line(at, at + Vector2(points * 1.8, 0), Color(MapView.PLAN_INK, 1.0 if lit else 0.35), 6.0 if lit else 2.5, true)
		if home >= 0 and _map.known.plan.patches[home].storey == all[i]:
			_key.draw_circle(at - Vector2(points * 0.6, 0), points * 0.24, MapView.RED, true, -1, true)
