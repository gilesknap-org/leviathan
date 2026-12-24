class_name HeightsLevel extends Level
# Halden Heights: three tokens, a sun that sticks, a parade that starts early, and a cable car.

const TOKENS := [&"heights_token_arcade", &"heights_token_golf", &"heights_token_lake"]

var sky: HeightsSky
var viewing := false

static func tokens() -> int:
	var n := 0
	for t in TOKENS:
		n += int(bool(Game.flag(t)))
	return n

static func goal() -> String:
	if Game.flag(&"heights_parade_done"):
		return "Take the cable car"
	match tokens():
		0: return "Find three brass tokens"
		1: return "Two more tokens"
		2: return "One more token"
	return "Take the tokens to the cable car"

func _ready() -> void:
	_sort_surfaces()
	for m: MeshInstance3D in get_node("Geo").get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and String(n.name).begins_with("part__")):
		m.visible = false
	for m: MeshInstance3D in get_node("Rock").find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var panel := find_child("SkyPanel", true, false) as Node3D
	if panel:
		panel.add_child(HeightsParts.part(panel, "skypanel"))
		HeightsParts.block(panel, Vector3(2.9, 2.4, 0.2), Vector3(0, 1.2, 0))
	super()
	sky = get_tree().get_first_node_in_group(&"heights_sky")
	if sky:
		sky.to(_stage(), 0.0)

## The builder puts every one-off mesh on one metal body. Their names say what they are really made of.
func _sort_surfaces() -> void:
	var geo := get_node("Geo")
	var metal := geo.get_node_or_null("Body_metal") as StaticBody3D
	if not metal:
		return
	var names: Array[String] = []
	for n in geo.get_children():
		if n is MeshInstance3D and "__" in n.name and not String(n.name).begins_with("air__") and not String(n.name).begins_with("part__"):
			names.append(String(n.name).get_slice("__", 0))
	var bodies := {}
	var i := 0
	for s: CollisionShape3D in metal.get_children():
		if not s.shape is ConcavePolygonShape3D or not String(s.name).begins_with("Custom"):
			continue
		var kind := names[i] if i < names.size() else "metal"
		i += 1
		if kind == "metal":
			continue
		if not bodies.has(kind):
			var b := StaticBody3D.new()
			b.name = "Sorted_" + kind
			b.collision_layer = Layers.WORLD
			b.collision_mask = 0
			b.set_meta(&"surface", StringName(kind))
			geo.add_child(b)
			bodies[kind] = b
		s.reparent(bodies[kind])

func _start() -> void:
	Game.flag_changed.connect(_on_flag)
	Game.set_objective(goal())
	_wire("GalleryGame", &"won", _on_gallery)
	_wire("Course", &"holed", _on_hole)
	_wire("Parade", &"won", _on_parade_won)
	_wire("CableCar", &"leaving", _on_leaving)
	_wire("TokenSlot", &"used", _on_slot)
	_wire("ParadeCue", &"player_entered", func(_p: Player) -> void: _maybe_parade())
	if Game.flag(&"heights_parade_done") and Game.flag(&"heights_paid"):
		_node("CableCar").call(&"admit")
	if Game.flag(&"heights_token_arcade") and _node("GalleryGame"):
		_node("GalleryGame").set("stopped", true)
	_wire("FirstLook", &"player_entered", func(_p: Player) -> void: _first_look())
	if tokens() == 3:
		Game.set_flag(&"heights_all_tokens")
	_open_sky(false)
	_tannoy()

func _first_look() -> void:
	if Game.flag(&"heights_seen_sea"):
		return
	Game.set_flag(&"heights_seen_sea")
	await Story.cutscene(&"cs_heights")
	Game.set_objective(goal())

func _node(id: String) -> Node:
	return find_child(id, true, false)

func _wire(id: String, what: StringName, to: Callable) -> void:
	var n := _node(id)
	if n:
		n.connect(what, to)

func _stage() -> int:
	return HeightsSky.PARADE if Game.flag(&"heights_parade_done") else mini(tokens(), 3)

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	if id in TOKENS:
		Game.set_objective(goal())
		if sky:
			sky.to(_stage(), 7.0 if tokens() < 3 else 10.0)
		if tokens() == 3:
			Game.set_flag(&"heights_all_tokens")
		if tokens() == 2:
			Fx.shake(0.12)

# ---- the attractions ---------------------------------------------------

func _on_gallery(points: int) -> void:
	if points < HeightsGallery.TARGET or Game.flag(&"heights_gallery_won"):
		return
	Game.set_flag(&"heights_gallery_won")
	await get_tree().create_timer(2.2, false).timeout
	(_node("GalleryGame") as HeightsGallery).halt()
	Game.set_flag(&"heights_lights_out")
	WorldFx.current.set_power("arcade", false)
	await get_tree().create_timer(1.6, false).timeout
	var fight := _node("FightArcade") as EncounterZone
	if fight:
		fight.start()

func _on_hole(hole: int, _strokes: int) -> void:
	var course := _node("Course") as HeightsGolf
	Game.set_flag(&"score_golf", course.total())
	if hole == 8:
		Game.set_flag(&"heights_sky_open")
		_open_sky(true)
	if course.played() == 9:
		Game.set_flag(&"heights_full_round")

## Hole nine ends beyond the sky. Somebody left the panel on the latch.
func _open_sky(now: bool) -> void:
	var panel := _node("SkyPanel") as Node3D
	if not panel or not Game.flag(&"heights_sky_open"):
		return
	if now:
		Sfx.play(&"door_open", panel.global_position, 3.0)
		var t := panel.create_tween()
		t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		t.tween_property(panel, "position:y", panel.position.y + 2.5, 1.8)
	else:
		panel.position.y += 2.5

# ---- the end -----------------------------------------------------------

func _maybe_parade() -> void:
	if tokens() >= 3 and not Game.flag(&"heights_parade_done"):
		(_node("Parade") as HeightsParade).start()

func _on_parade_won() -> void:
	Game.set_objective(goal())
	Music.sting(&"victory_sting")
	var show := HeightsRockets.new()
	show.shots = 18
	add_child(show)
	show.global_position = Vector3(0, 2, 24)

func _on_slot(_p: Player) -> void:
	Game.set_flag(&"heights_paid")
	for i in 3:
		HeightsParts.chirp(self, "coin", 0.9 + i * 0.12)
		await get_tree().create_timer(0.32, false).timeout
	_node("CableCar").call(&"admit")

func _on_leaving() -> void:
	await get_tree().create_timer(9.0, false).timeout
	finish()

# ---- the voice of the management ---------------------------------------

## Dance music from the horns while things are pleasant; nothing at all once the sun sticks.
func _tannoy() -> void:
	var horn := HeightsParts.play(self, "promenade", Vector3(0, 6, -6), -7.0, 1.0, 90.0, true)
	horn.name = "Horn"
	horn.unit_size = 14.0

func _process(delta: float) -> void:
	var horn := get_node_or_null("Horn") as AudioStreamPlayer3D
	if horn:
		var want := [1.0, 0.94, 0.82, 0.5][mini(tokens(), 3)] as float
		horn.pitch_scale = move_toward(horn.pitch_scale, want, delta * 0.03)
		var loud := -60.0 if tokens() >= 3 or Game.in_combat() else -7.0
		horn.volume_db = move_toward(horn.volume_db, loud, delta * 20.0)
