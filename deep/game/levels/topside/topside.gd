extends Level
# Topside. The light, the sea and the grass are in topside_light.gd; each thing with a mind of its own has its own script.
# This one joins them up: what the flags do, what she does when the sun reaches her, and the way out.

const TODO := {topside_rope = "Take the rope by the fire", topside_drill = "Stop the drill on the west hill", puzzle_lens = "Turn the lighthouse lens towards the sun", topside_biscuit = "Follow the cries below the crater"}

## Feet this low are out of their depth.
const DEEP := TopsideLight.SEA - 1.4

var light: TopsideLight
var birds := TopsideBirds.new()
var biscuit: Biscuit
var _mast := StaticBody3D.new()
var _mast_down := false
var _turning := false
var _drill: AudioStreamPlayer3D
var _feet := ""
## The last few places the player stood in the dry, oldest first.
var _dry: Array[Vector3] = []
var _dry_wait := 0.0
var _washed := false
var _cut := 0
## When the sea last put the player back, in seconds of play.
var _washed_at := -99.0
var _clock := 0.0
var _lost_wait := 0.0
## Enemies of a running fight that are far away and not getting nearer: id to checks in a row, and where it was.
var _astray := {}
var _ground: Image
var _body_ground: Node

## Saves from before the sunrise was kept: whoever is past the lamp room has seen it. The lens asks before _ready().
func _enter_tree() -> void:
	super()
	if Game.flag(&"puzzle_lens") and (Game.looking or Game.checkpoint_id and "Puzzle_lens" not in Game.checkpoint_id):
		Game.set_flag(&"topside_turned")

func _ready() -> void:
	light = TopsideLight.new()
	light.name = "Light"
	light.turned = 1.0 if Game.flag(&"topside_turned") else 0.0
	add_child(light)
	light.setup(self)
	add_child(birds)
	_stone()
	add_child(TopsidePools.new())
	Story.cutscene_started.connect(func(_id: StringName) -> void: _hands(false))
	Story.cutscene_finished.connect(func(_id: StringName) -> void: _hands(true))
	LateWays.join(self)
	super()
	_ring()
	_prop_mast()

## You wake where the first camera lies: a pair of arms holding a wrench would hang in the sky.
func _hands(there: bool) -> void:
	if is_instance_valid(player) and player.view:
		player.view.hands.visible = there

func _start() -> void:
	light.meadow.waders.append(player)
	Coop.tale.readied.connect(_wade)
	_wade()
	birds.settle_puffins(func(x: float, z: float) -> float: return _floor(x, z))
	_ground = light.paint_image()
	_body_ground = get_node("Rock").get_node_or_null("Body_stone")
	Game.flag_changed.connect(_on_flag)
	(find_child("Nellie") as TopsideNellie).lead_to(find_child("WinchPost"))
	(find_child("Blowhole") as TopsideBlowhole).went_down.connect(_leave)
	(find_child("Lift") as Interactable).used.connect(_on_lift)
	var ends := find_child("PairMast") as PairMast
	if ends:
		ends.lifted.connect(_on_lift.bind(null))
	(find_child("DrillStop") as Interactable).used.connect(_on_drill)
	(find_child("CampZone") as TriggerVolume).player_entered.connect(_on_camp)
	_drill = TopsideSound.loop("drill", find_child("DrillStop"), 0.0, 14.0, 160.0) if not Game.flag(&"topside_drill") else null
	_meet_biscuit()
	_sounds()
	_pick_up_where_you_were()

## The grass bends for the other one too.
func _wade() -> void:
	light.meadow.waders = light.meadow.waders.filter(func(w: Variant) -> bool: return is_instance_valid(w) and not w is CoopPartner)
	if Coop.together():
		light.meadow.waders.append(Coop.people.partner)

## A save made half-way through: what the flags did then has to be done again.
func _pick_up_where_you_were() -> void:
	(find_child("Lift") as Interactable).enabled = Game.flag(&"topside_saddle") and not Game.flag(&"topside_biscuit")
	(find_child("DrillStop") as Interactable).enabled = not Game.flag(&"topside_drill")
	if Game.flag(&"puzzle_lens") and not Game.flag(&"topside_turned"):
		# The lamp room needs a moment to notice who is in it
		await get_tree().create_timer(1.0, false).timeout
		_turn_to_the_sun()
	elif Game.flag(&"puzzle_lens") or Game.flag(&"topside_drill"):
		_next_job()

# ---- flags -------------------------------------------------------------

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	match id:
		&"puzzle_lens":
			_turn_to_the_sun()
		&"topside_saddle":
			(find_child("Lift") as Interactable).enabled = true
			Game.set_objective("Lift the mast")
		&"topside_open":
			birds.startle(4.0)
			_next_job()
		&"topside_drill":
			(find_child("DrillStop") as Interactable).enabled = false
			_still_the_drill()
			_next_job()
		&"topside_biscuit":
			# The host does this itself when the scene is over
			if Coop.guest:
				_set_free()
			_next_job()
		&"topside_nellie":
			birds.startle(3.0)
			Story.direct(&"dt_afloat")
		&"topside_rope":
			_give_job()

## The smoke has been followed: now it is the rope that matters.
func _on_camp(_who: Player) -> void:
	if not Game.flag(&"topside_rope") and not Story.in_cutscene:
		_give_job()

func _next_job() -> void:
	await get_tree().create_timer(4.0, false).timeout
	while Game.in_combat() or Story.in_cutscene:
		await get_tree().create_timer(1.0, false).timeout
	_give_job()

func _give_job() -> void:
	var left := TODO.keys().filter(func(id: String) -> bool: return not Game.flag(StringName(id)))
	if left.is_empty():
		Game.set_objective("Go down the blowhole as she breathes in")
	elif left.has("puzzle_lens") and left.has("topside_drill") and not left.has("topside_rope"):
		Game.set_objective("Turn the lighthouse lens towards the sun. Stop the west hill drill")
	else:
		Game.set_objective(TODO[left[0]])

## The best thing in the level. Four stones light along the coast; a long pause; and then the shadows start to move.
func _turn_to_the_sun() -> void:
	# Whoever comes back just as the lens is solved hears of it twice: from the save and from the other
	if _turning:
		return
	_turning = true
	var lens := find_child("Lens") as TopsideLens
	# It happens out of doors, and waits until you are there to see it
	if lens.indoors():
		await get_tree().create_timer(5.0, false).timeout
		Fx.shake(0.12)
		Game.set_objective("Look outside")
		var patience := 60.0
		while lens.indoors() and patience > 0.0:
			await get_tree().create_timer(0.25, false).timeout
			patience -= 0.25
	lens.shine()
	await get_tree().create_timer(6.0, false).timeout
	Game.set_flag(&"topside_turned")
	Fx.shake(0.45)
	TopsideSound.flat("turning", self, 0.0, &"Sfx", false)
	birds.startle(9.0)
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(light, "turned", 1.0, 15.0)
	t.parallel().tween_method(func(v: float) -> void: Fx.shake(0.10 * sin(v * PI)), 0.0, 1.0, 14.0)
	get_tree().create_timer(7.0, false).timeout.connect(Story.direct.bind(&"dt_turn"))
	await t.finished
	keep_progress()
	_next_job()
	_play_morning()

## A tune of its own for this one minute. The level's theme keeps quiet meanwhile.
func _play_morning() -> void:
	var tune := TopsideSound.flat("morning", self, -6.0, &"Music", false)
	while is_instance_valid(tune) and tune.playing and not Game.in_combat():
		Music.set_state(&"silence")
		await get_tree().create_timer(0.5, false).timeout
	if is_instance_valid(tune):
		create_tween().tween_property(tune, "volume_db", -60.0, 1.5)
	Music.set_state(StringName(zone.music) if is_instance_valid(zone) else &"calm")

func _on_drill(_p: Player) -> void:
	Game.set_flag(&"topside_drill")
	# The hardest fight is over: the next one must not cost it again
	(find_child("RigEdge") as Checkpoint).activate()

func _still_the_drill() -> void:
	if _drill:
		create_tween().tween_property(_drill, "pitch_scale", 0.05, 3.0)
		create_tween().tween_property(_drill, "volume_db", -40.0, 3.4)
	Fx.shake(0.5)
	TopsideSound.once("sigh", find_child("DrillStop"), 3.0, 40.0, 0.7)

# ---- Biscuit -----------------------------------------------------------

func _meet_biscuit() -> void:
	var at: Node3D = find_child("Trapped")
	biscuit = (load("res://people/biscuit/biscuit.tscn") as PackedScene).instantiate()
	biscuit.position = at.global_position
	biscuit.rotation.y = at.global_rotation.y
	biscuit.following = false
	add_child(biscuit)
	if Game.flag(&"topside_biscuit"):
		biscuit.global_position = player.global_position + player.basis.z * 2.0
		biscuit.set_following(true)
		light.meadow.waders.append(biscuit)
		_drop_mast(true)
		return
	biscuit.trap(true)

## The host's, by the one who lifts it alone or by the two of them. The guest sees it fall.
func _on_lift(_p: Player) -> void:
	if _mast_down:
		return
	(find_child("Lift") as Interactable).enabled = false
	_drop_mast(false)
	if Coop.guest:
		return
	Coop.tell(self, &"mast", null)
	Sfx.play(&"metal_groan", biscuit.global_position)
	await get_tree().create_timer(1.7, false).timeout
	await Story.cutscene(&"cs_biscuit")
	_set_free()
	_give_job()
	keep_progress()

func coop_told(what: StringName, _value: Variant) -> void:
	if what == &"mast":
		_on_lift(null)

func _set_free() -> void:
	# Whoever comes in between the lifting and the end of the scene has not seen it fall
	if not _mast_down:
		_drop_mast(true)
	biscuit.trap(false)
	biscuit.set_following(true)
	if biscuit not in light.meadow.waders:
		light.meadow.waders.append(biscuit)

## The mast's own collision, so that it can go when the mast does.
func _prop_mast() -> void:
	_mast.collision_layer = 1
	_mast.set_meta(&"surface", &"metal")
	var at: Vector3 = (find_child("Trapped") as Node3D).global_position
	var a := at + Vector3(-10.4, 0.8, 6.1)
	var b := at + Vector3(5.2, 1.1, -1.9)
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, a.distance_to(b))
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(Basis.looking_at(b - a), (a + b) * 0.5)
	_mast.add_child(shape)
	# A child of the thing you lift it by, so that it does not hide that from you
	find_child("Lift").add_child(_mast)
	_mast.global_transform = Transform3D.IDENTITY
	# The paths run under it. Parasites scramble through; people have to go round or over
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Enemy:
			_mast.add_collision_exception_with(n))

func _drop_mast(at_once: bool) -> void:
	_mast_down = true
	_mast.process_mode = Node.PROCESS_MODE_DISABLED
	_mast.collision_layer = 0
	for m: Node3D in get_tree().get_nodes_in_group(&"fallen_mast"):
		# Two may have it up a hand's breadth already
		var lay: Vector3 = m.get_meta(&"lay", m.position)
		var aside := Transform3D(m.basis, lay + Vector3(-2.6, -0.5, -2.8))
		if m.name == "Cable2":
			aside = _loose_end(m as MeshInstance3D, aside)
		if at_once:
			m.transform = aside
			continue
		var t := create_tween()
		t.tween_property(m, "position", lay + Vector3(-0.4, 0.9, -0.5), 1.5).set_trans(Tween.TRANS_SINE)
		t.tween_property(m, "transform", aside, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

## The stay that was moored uphill would end in the air once the mast lies aside, across whoever stands there: from the mast
## it hangs to the ground.
func _loose_end(stay: MeshInstance3D, at: Transform3D) -> Transform3D:
	var points: PackedVector3Array = stay.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top := at * points[0]
	var way := at * points[-1] - top
	var turn := Basis(Quaternion(way.normalized(), (way + Vector3.DOWN * 0.7).normalized()))
	return Transform3D(turn * at.basis, top + turn * (at.origin - top))

# ---- the place ---------------------------------------------------------

## Dry-stone things ring like stone, not like the steel the kit takes for granted.
func _stone() -> void:
	var geo := get_node("Geo")
	var metal := geo.get_node_or_null("Body_metal")
	if not metal:
		return
	var stones := {}
	for m: MeshInstance3D in geo.find_children("stone_*", "MeshInstance3D", false, false):
		stones[m.position.snapped(Vector3.ONE * 0.01)] = true
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"surface", &"stone")
	geo.add_child(body)
	for s: CollisionShape3D in metal.find_children("*", "CollisionShape3D", false, false):
		if stones.has(s.position.snapped(Vector3.ONE * 0.01)):
			s.reparent(body)

## The settlers' stones stand here themselves until the puzzle brings its own. What is solid of them goes too: it lies in Geo's common body.
func _ring() -> void:
	var room := find_child("Puzzle_ring")
	if ResourceLoader.exists("res://puzzles/ring/ring.tscn"):
		for m: Node3D in get_tree().get_nodes_in_group(&"own_ring"):
			for s: CollisionShape3D in get_node("Geo").find_children("*", "CollisionShape3D", true, false):
				if s.global_position.is_equal_approx(m.global_position):
					s.queue_free()
			m.queue_free()
	elif room:
		for c in room.get_children():
			c.queue_free()

func _floor(x: float, z: float) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 95, z), Vector3(x, -20, z), 1))
	return hit.position.y if hit else 0.0

func _sounds() -> void:
	# The bed, sea, wind and larks, is amb_topside, named by the zones. These are the parts that are somewhere
	for at: Vector3 in [Vector3(112, -2, 40), Vector3(110, -2, -15), Vector3(-100, -2, 0), Vector3(20, -2, -152), Vector3(20, -2, 145)]:
		var spot := Marker3D.new()
		spot.position = at
		add_child(spot)
		Sfx.loop(&"sea", spot, -3.0, &"Ambience")
	for cooking: StringName in [&"stove", &"frying"]:
		Sfx.loop(cooking, find_child("Stove"))
	Sfx.loop(&"campfire", find_child("Fire"))

func _process(delta: float) -> void:
	if not is_instance_valid(player) or not _ground or not _body_ground:
		return
	_mind_the_sea(delta)
	_mind_the_lost(delta)
	# What is underfoot: turf, sand, or hide
	var c := _ground.get_pixel(clampi(int((player.global_position.x + 130.0) * 2.0), 0, _ground.get_width() - 1), clampi(int((player.global_position.z + 170.0) * 2.0), 0, _ground.get_height() - 1))
	var feet := "sand" if c.b > 0.5 else "dirt" if c.g > 0.45 else "grass" if c.r > 0.35 else "stone"
	if feet != _feet:
		_feet = feet
		_body_ground.set_meta(&"surface", StringName(feet))

## A parasite that has fallen off the island, or lost the player on another hill, would hold its fight open for ever.
func _mind_the_lost(delta: float) -> void:
	_lost_wait -= delta
	if _lost_wait > 0.0 or Coop.guest:
		return
	_lost_wait = 2.0
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.global_position.y < DEEP - 1.0:
			e.queue_free()
		var zone_of := e.get_parent() as EncounterZone
		var id := e.get_instance_id()
		var was: Array = _astray.get(id, [0, Vector3.INF])
		# On its way to you is not astray, however far. Hunting without getting anywhere is
		var coming: bool = e.is_hunting() and e.global_position.distance_to(was[1]) > 1.5
		if not e.alive or not zone_of or not zone_of.running or coming and was[0] > 0 or Coop.players().any(func(p: Player) -> bool: return e.global_position.distance_to(p.global_position) < 22.0):
			_astray.erase(id)
			continue
		_astray[id] = [was[0] + 1, e.global_position]
		# Ten seconds: shown the way. Half a minute, and nobody has seen it: gone
		if was[0] == 4:
			e.alert(Coop.nearest(e.global_position).global_position)
		elif was[0] > 14 and not Coop.watchers(get_viewport().get_camera_3d()).any(func(eye: Camera3D) -> bool: return EncounterZone._seen(eye, e.global_position)):
			_astray.erase(id)
			e.queue_free()

## Out of your depth, or over a cliff: the sea puts you back where you last stood in the dry, facing inland.
func _mind_the_sea(delta: float) -> void:
	_clock += delta
	if _washed or not player.alive or not player.controlled:
		return
	var at := player.global_position
	if at.y < DEEP:
		_wash_up()
		return
	_dry_wait -= delta
	if _dry_wait < 0.0 and player.is_on_floor():
		_dry_wait = 1.0
		# At the foot of the cliffs, with no way back up: the next wave but three fetches whoever stands there
		if at.y < 8.0 and _cut_off(at):
			_cut += 1
			if _cut > 5:
				_cut = 0
				_wash_up()
			return
		_cut = 0
		if at.y < TopsideLight.SEA - 0.2:
			return
		_dry.append(at)
		if _dry.size() > 3:
			_dry.pop_front()

## No way on foot from here to the beach where one begins. On that beach itself, with its boat and its broken jetty, nobody is.
func _cut_off(at: Vector3) -> bool:
	if at.x > 90.0:
		return false
	var home := (find_child("PlayerStart") as Node3D).global_position
	var query := NavigationPathQueryParameters3D.new()
	query.map = get_world_3d().navigation_map
	query.start_position = at
	query.target_position = home
	query.navigation_layers = 5
	# The whole island is a long way round, and the ways are not there in the first seconds: then nobody is cut off
	query.path_search_max_polygons = 0
	if NavigationServer3D.map_get_iteration_id(query.map) == 0 or NavigationServer3D.map_get_closest_point(query.map, home).distance_to(home) > 3.0:
		return false
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	return result.path.is_empty() or result.path[0].distance_to(at) > 3.0 or result.path[-1].distance_to(home) > 3.0

func _wash_up() -> void:
	_washed = true
	Sfx.play(&"splash", player.global_position, 2.0)
	var layer := CanvasLayer.new()
	var cover := ColorRect.new()
	cover.color = Color(0.02, 0.10, 0.13, 0.0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	add_child(layer)
	var t := create_tween()
	t.tween_property(cover, "color:a", 1.0, 0.25)
	await t.finished
	var back: Vector3 = _dry[0] if _dry else (find_child("PlayerStart") as Node3D).global_position
	# In again so soon: the dry place was a ledge with no way off it. Go back to somewhere that is somewhere
	if _clock - _washed_at < 25.0:
		for c: Checkpoint in find_children("*", "Checkpoint", true, false):
			if c.used and c.save_key() == Game.checkpoint_id:
				back = c.spawn_transform().origin
		_dry.clear()
	_washed_at = _clock
	var inland := Vector3(-5, 0, 18) - back
	player.place(Transform3D(Basis(Vector3.UP, atan2(-inland.x, -inland.z)), back + Vector3.UP * 0.1))
	player.velocity = Vector3.ZERO
	t = create_tween()
	t.tween_interval(0.35)
	t.tween_property(cover, "color:a", 0.0, 0.9)
	t.tween_callback(layer.queue_free)
	_washed = false

func _leave() -> void:
	finish()
