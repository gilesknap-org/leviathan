class_name HeightsLevel extends Level
# Halden Heights: three tokens, a sun that sticks, and a parade that starts early. Nobody gets out before it is over (gate.gd).

const TOKENS := [&"heights_token_arcade", &"heights_token_golf", &"heights_token_lake"]

## The puzzle room has no walking mesh of its own.
const VILLAGE := AABB(Vector3(16.0, 0.0, -35.5), Vector3(15.2, 6.0, 11.2))

var sky: HeightsSky
var viewing := false
var _footing := Vector3(57, 0.1, 0)
var _astray := 0.0
var _lost_at := Vector3.INF

static func tokens() -> int:
	var n := 0
	for t in TOKENS:
		n += int(bool(Game.flag(t)))
	return n

static func goal() -> String:
	if Game.flag(&"heights_parade_done"):
		return "Go back down the stairs to the Kettle"
	if Game.flag(&"heights_arcade_done") and not Game.flag(&"heights_token_arcade"):
		return "Take the token from the cashier's cage"
	match tokens():
		0: return "Find three brass tokens"
		1: return "Find two more tokens"
		2: return "Find the last token"
	return "Go to the promenade for the parade"

func _ready() -> void:
	_sort_surfaces()
	for m: MeshInstance3D in get_node("Geo").get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and String(n.name).begins_with("part__")):
		m.visible = false
	for m: MeshInstance3D in get_node("Rock").find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var panel := _node("SkyDoor/SkyPanel") as Node3D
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
	way_out(_node("WayOut") as TriggerVolume, func() -> void:
		if Game.flag(&"heights_parade_done"):
			finish())
	_mind_the_way_out()
	_wire("ParadeCue", &"player_entered", func(_p: Player) -> void: _maybe_parade())
	var fight := _node("FightArcade") as EncounterZone
	if Game.flag(&"heights_arcade_done") or fight and fight.running:
		_node("GalleryGame").set("stopped", true)
	_wire("FirstLook", &"player_entered", func(_p: Player) -> void: _first_look())
	if tokens() == 3:
		Game.set_flag(&"heights_all_tokens")
	_open_sky(false)
	if Coop.guest:
		if Game.flag(&"heights_lights_out"):
			_follow(&"heights_lights_out")
	_mood()

## The guest's copy: what the host's script has done, told by its flag.
func _follow(id: StringName) -> void:
	match id:
		&"heights_lights_out":
			(_node("GalleryGame") as HeightsGallery).halt()
			WorldFx.current.set_power("arcade", false)
		&"heights_parade_done":
			_mood()

func coop_told(_what: StringName, value: Variant) -> void:
	var at := CoopWorld.node_at(value[0]) if value[0] else self as Node
	if at:
		HeightsParts.chirp(at, value[1], value[2], value[3])

func _first_look() -> void:
	if Game.flag(&"heights_seen_sea"):
		return
	Game.set_flag(&"heights_seen_sea")
	Sfx.play(&"turnstile", Vector3(59.0, 1.0, 0.0))
	await Story.cutscene(&"cs_heights")
	Game.set_objective(goal())

## Only what the level itself put under Play: a puzzle's room has nodes of its own, and may use the same names.
func _node(id: String) -> Node:
	return get_node_or_null("Play/" + id)

func _wire(id: String, what: StringName, to: Callable) -> void:
	var n := _node(id)
	if n:
		n.connect(what, to)

func _stage() -> int:
	return HeightsSky.PARADE if Game.flag(&"heights_parade_done") else mini(tokens(), 3)

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	if Coop.guest:
		_follow(id)
	if id == &"heights_parade_done":
		_mind_the_way_out()
	if id == &"heights_arcade_done":
		Game.set_objective(goal())
	if id in TOKENS:
		Game.set_objective(goal())
		_mood()
		if sky:
			sky.to(_stage(), 7.0 if tokens() < 3 else 10.0)
		if tokens() == 3:
			Game.set_flag(&"heights_all_tokens")
			# The loudspeaker calls everybody to the promenade
			Story.direct(&"dh_parade", true)
			# Whoever waits on the promenade already does not come in again
			if Coop.host and (_node("ParadeCue") as TriggerVolume).has_player():
				_maybe_parade()
		if tokens() == 2:
			Fx.shake(0.12)
	if id in TOKENS or id == &"saved_dobbs":
		keep_progress()

# ---- the attractions ---------------------------------------------------

func _on_gallery(points: int) -> void:
	# Not on heights_gallery_won: whoever dies in the fight that follows must be able to start it again
	if points < HeightsGallery.TARGET or Game.flag(&"heights_arcade_done"):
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
	var panel := _node("SkyDoor/SkyPanel") as Node3D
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
		var parade := _node("Parade") as HeightsParade
		if not parade.begun():
			# With the lake token last you come at it from the side where no checkpoint stands
			(_node("CheckParade") as Checkpoint).activate()
			parade.start()

func _on_parade_won() -> void:
	_mood()
	Game.set_objective(goal())
	Music.sting(&"victory_sting")
	var show := HeightsRockets.new()
	show.shots = 18
	add_child(show)
	show.global_position = Vector3(0, 2, 24)
	keep_progress()

## The end of the passage, where everybody comes in. One starts there, so it watches only once the parade is over, and not at all
## when somebody has come up again to look round: then the call plate by the door leads back (WayBack).
func _mind_the_way_out() -> void:
	if not Game.flag(&"heights_parade_done"):
		return
	for handle: Node in find_child("DoorKettle", true, false).find_children("*", "Interactable", false, false):
		(handle as Interactable).enabled = false
	if not Game.looking:
		# It leads to the Kettle as it was before all this
		(_node("ToKettle") as WayBack).enabled = false
		_node("WayOut").set_deferred(&"monitoring", true)

# ---- falls --------------------------------------------------------------

## Behind the scenery there are places nobody was meant to stand. Anyone who gets into one is put back where they last
## stood on proper ground, a little sorer.
func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or not player.alive or Story.in_cutscene:
		return
	var at := player.global_position
	var ground := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at)
	if player.is_on_floor() and ground.distance_to(at) < 0.8:
		_footing = at
		_astray = 0.0
	elif at.y < -3.2:
		_put_back()
	elif ground.distance_to(at) > 1.0 and at.y < 2.3 and not VILLAGE.has_point(at):
		_astray = _astray + delta if at.distance_to(_lost_at) < 3.0 else 0.0
		if _astray == 0.0:
			_lost_at = at
		if _astray > (5.0 if at.y < -0.6 else 15.0):
			_put_back()

func _put_back() -> void:
	var fell := player.global_position.y < -0.6
	_astray = 0.0
	player.velocity = Vector3.ZERO
	player.global_position = _footing + Vector3.UP * 0.1
	player.reset_physics_interpolation()
	Fx.shake(0.5, player.global_position, 6.0)
	if fell:
		player.take_hit(Hit.make(10.0, &"fall", null, player.global_position + Vector3.UP, Vector3.UP))

# ---- how it sounds -----------------------------------------------------

## The waltz while things are pleasant. Once the sun sticks it stops finding this funny.
func _mood() -> void:
	var on_edge := tokens() >= 2 and not bool(Game.flag(&"heights_parade_done"))
	for z: Zone in find_children("*", "Zone", true, false):
		if String(z.name).begins_with("Quiet_"):
			continue
		if z.has_meta(&"cheerful") or z.music == "calm":
			z.set_meta(&"cheerful", true)
			z.music = "tense" if on_edge else "calm"
	if Music._base == (&"calm" if on_edge else &"tense"):
		Music.set_state(&"tense" if on_edge else &"calm")
