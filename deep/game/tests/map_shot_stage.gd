extends Node

func _v(text: String) -> Vector3:
	var p := text.split_floats(",")
	return Vector3(p[0], p[1], p[2])

## whole=l1_station:0.5,kettle:1 revealed=1: all places, so much of each walked, the nearest to its start first.
func _whole(opt: Dictionary) -> void:
	var view := WholeView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(view)
	await get_tree().process_frame
	for part: String in opt.whole.split(","):
		var id := StringName(part.get_slice(":", 0))
		view.known[id] = walked(LevelPlan.of(id), part.get_slice(":", 1).to_float())
		view.titles[id] = Game.LEVELS.filter(func(l: Dictionary) -> bool: return l.id == id)[0].title
		view.here = id
	view.revealed = opt.has("revealed")
	view.show_all()
	print("joined: drawn ", view.parts())

## A level of which so much has been walked, out from its first patch.
static func walked(plan: LevelPlan, much: float) -> MapKnown:
	var known := MapKnown.new(plan)
	var from: Array = plan.patches[plan.start].at
	var order := range(plan.patches.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var p: Array = plan.patches[a].at
		var q: Array = plan.patches[b].at
		return Vector3(p[0] - from[0], (p[1] - from[1]) * 2.0, p[2] - from[2]).length() < Vector3(q[0] - from[0], (q[1] - from[1]) * 2.0, q[2] - from[2]).length())
	for i: int in order:
		if known.share() >= much:
			break
		if plan.patches[i].plain:
			known.seen[i] = 1
	return known

## book=0 (map), 1 (all places) or 2 (journal): the notebook as it is in the level, whose own picture is left out.
## zones= as for a map. text= is the objective, size= the size of what is read in play, pad=1 the pad's buttons.
func _book(opt: Dictionary) -> void:
	get_viewport().disable_3d = true
	var id := StringName(opt.level)
	var zones := {}
	for z: String in opt.get("zones", "").split(",", false):
		zones[z] = true
	Settings.values.hud_size = float(opt.get("size", "1"))
	Game.step = Game.LEVELS.map(func(l: Dictionary) -> StringName: return l.id).find(id)
	Game.level_states = {String(id): {zones = zones, items = {}, objective = opt.get("text", "").replace("+", " ")}}
	Game.reached = ["x"]
	var level: Level = load(Game.level_path(id)).instantiate()
	level.intro_cutscene = &""
	add_child(level)
	for i in 6:
		await get_tree().physics_frame
	level.player.global_position = _v(opt.at)
	level.player.rotation.y = deg_to_rad(opt.at.get_slice(",", 3).to_float())
	for i in 30:
		await get_tree().physics_frame
	if opt.has("save"):
		Game.checkpoint_id = opt.save
	Controls.pad_active = opt.has("pad")
	level.hud.open_screen("res://ui/notebook.gd", {page = int(opt.book)})
	for i in 40:
		await get_tree().process_frame

func shoot(opt: Dictionary) -> void:
	if opt.has("book"):
		await _book(opt)
		await _save(opt)
		return
	if opt.has("whole"):
		await _whole(opt)
		await _save(opt)
		return
	var plan := LevelPlan.of(StringName(opt.level))
	var zones := {}
	for z: Dictionary in plan.zones:
		if opt.get("zones", "all") == "all" or z.name in opt.zones.split(","):
			zones[z.name] = true
	var items := {}
	for s: Dictionary in plan.secrets:
		if s.key.get_file() in opt.get("found", "").split(","):
			items[s.key] = true
	var view := MapView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(view)
	await get_tree().process_frame
	if opt.has("at"):
		var at := _v(opt.at)
		view.player = {at = at, yaw = deg_to_rad(opt.at.get_slice(",", 3).to_float()), patch = plan.patch_at(at)}
	if opt.has("goal"):
		view.goal = _v(opt.goal)
	if opt.has("save"):
		view.saved = _v(opt.save)
	view.show_level(MapKnown.from_state(plan, {zones = zones, items = items}))
	view.find_player()
	if opt.has("storey"):
		view.storey = int(opt.storey)
	if opt.has("zoom"):
		view.zoom = float(opt.zoom)
	if opt.has("centre"):
		view.centre = Vector2(opt.centre.split_floats(",")[0], opt.centre.split_floats(",")[1])
	view._place()
	print("storeys ", view.storeys(), " showing ", view.storey, " share ", view.known.share())
	await _save(opt)

func _save(opt: Dictionary) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(opt.out)
