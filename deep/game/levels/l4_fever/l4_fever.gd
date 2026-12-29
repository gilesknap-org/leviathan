extends Level
# The Fever. This script keeps what the whole level shares: which places are sick, how far each has healed,
# and the look of the air. The wind, the ride, the nodes and the chase have scripts of their own here.

const MATERIALS: Array[String] = ["tissue", "veil", "lamp", "rib", "vessel", "sick", "sicklamp", "blood", "cilia", "cilia_sick"]
## The air where she is well, and where she is not.
const WELL := {ambient = "50424c", ambient_energy = 1.55, fog = "1c1c38", fog_density = 0.012, volume = 0.018, volume_color = "8f9cd0",
	exposure = 1.52, contrast = 1.12, saturation = 1.04, shadows = "0a0a1e", lights = "fff4ec", sdfgi = 1.1}
const ILL := {ambient = "54484c", ambient_energy = 1.75, fog = "180f28", fog_density = 0.017, volume = 0.024, volume_color = "8c7898",
	exposure = 1.52, contrast = 1.12, saturation = 0.96, shadows = "0e0418", lights = "ffeedd", sdfgi = 1.1}
## name: centre, reach of the sickness, flag that heals it. Same order as `patches` in fever.gdshaderinc.
## Fights a player may leave behind, and how far off whoever is still in them gives up. In the bore that is before the next
## place that saves.
const LEFT_BEHIND := {Welcome = 55.0, GardenFight = 45.0, GardenRage = 26.0, BasinFight = 45.0, CanalRage = 45.0, Underneath = 55.0, Rapids = 55.0, ValveRoom = 55.0, FineVessel = 55.0, Bore1 = 35.0, Bore2 = 35.0}
const PLACES := [
	{flag = &"l4_garden", at = Vector3(-62, 13, 4), reach = 34.0},
	{flag = &"l4_nursery", at = Vector3(-40, -11, -88), reach = 48.0},
	{flag = &"l4_canal", at = Vector3(29, -4, -57), reach = 48.0},
	{flag = &"l4_gate", at = Vector3(0, 2, -34), reach = 14.0},
]

const TO_HEAL: Array[String] = ["", "Heal two more areas. Two lamps are still amber", "Heal the last area. One lamp is still amber", "Return to the Breathing Hall"]
## Seconds the cure takes to run from a node to the edge of its place.
const CURE := 14.0
const BLUE := Color("8fb8ff")
## The colour dress.py gives lights of sick places.
const HOT := Color("ff9434")
## Valves of the wound, and how far down it everybody must be for each to shut behind them.
const CLOSING := {Closing0 = 71.0, Closing1 = 125.0, Closing2 = 173.0}

## So near to the middle of the court both must be before the wardens stir.
const COURT := 17.0

## Set by the view renderer: nobody is playing.
var viewing := false
var healed: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var escort: FeverEscort
var biscuit: Biscuit
var rig: FeverRig
var _materials: Array[ShaderMaterial] = []
var _ill := -1.0
var _lamps: Array[MeshInstance3D] = []
var _footing := Vector3(0, 0.2, 22)
var _wait := 0.0
var _met := false
var _asking := false
## Whoever waits in the hall has been told so.
var _told_hall := false
var _cilia: Array[ShaderMaterial] = [load("res://levels/l4_fever/materials/cilia.tres"), load("res://levels/l4_fever/materials/cilia_sick.tres")]
var _siege_wait := 0.0
# How far down the wound the last valve is that has closed behind everybody
var _shut_at := -1.0
var _held := {}
var _few := 0.0
# Enemy -> [seconds it was out of sight and came no nearer, times it was let in again, how near it has been]
var _sulking := {}
# Fight -> seconds since anybody in it took part
var _stalled := {}
var _count := 0
var _lanterns: Array[Node3D] = []
var _lit_from := Vector3.INF

func _ready() -> void:
	theme = &"l4"
	var spots := []
	for p: Dictionary in PLACES:
		spots.append(Vector4(p.at.x, p.at.y, p.at.z, p.reach))
	while spots.size() < 8:
		spots.append(Vector4(0, -900, 0, 1))
	for id in MATERIALS:
		var m: ShaderMaterial = load("res://levels/l4_fever/materials/%s.tres" % id)
		m.set_shader_parameter(&"patches", spots)
		_materials.append(m)
	for body: Node in get_node("Rock").find_children("*", "CollisionObject3D", true, false):
		body.set_meta(&"surface", "flesh")
	for i in PLACES.size():
		healed[i] = 1.0 if Game.flag(PLACES[i].flag) else 0.0
	_show_healing()
	if Coop.active and not Game.flag(&"warden_truce") and not Game.flag(&"l4_hub"):
		_close_the_throat()
	LateWays.join(self)
	super()
	_lay_out()

## With two: a ring of muscle across the way on, behind the wardens, until both have met them. One could walk past to the hall while
## the other was still at the rope, and nobody would ever come along.
func _close_the_throat() -> void:
	var ring := FeverValve.new()
	ring.name = "Throat"
	ring.radius = 2.75
	ring.flag = &"warden_truce"
	ring.position = Vector3(0, 11.6, 57)
	add_child(ring)

func _part(id: String) -> Node:
	return find_child(id, true, false)

func _start() -> void:
	set_physics_process(true)
	_footing = player.global_position
	var canal: FeverCanal = _part("Canal")
	if canal:
		canal.valve = _part("GreatValve")
	rig = _part("Rig")
	Game.flag_changed.connect(_on_flag)
	zone_entered.connect(_on_zone)
	for z: Zone in find_children("*", "Zone", true, false):
		z.player_left.connect(_out_of.bind(z))
	_hook(&"HubSeen", func() -> void: Game.set_flag(&"l4_hub"))
	_all_healed()
	if _part(&"TheEnd"):
		way_out(_part(&"TheEnd"), _end)
	_hook(&"KinTrigger", func() -> void:
		if escort.survivors():
			Game.set_flag(&"l4_side"))
	for pair: Array in [["GardenNode", "GardenRage"], ["CanalNode", "CanalRage"]]:
		var node: FeverNode = _part(pair[0])
		var rage: EncounterZone = _part(pair[1])
		if node:
			node.opened.connect(rage.start)
			node.burnt.connect(_scour.bind(node))
	# Whoever is quick crosses the save between two waves. What they won is saved too, once it is won, however far on they are
	for pair: Array in [["Bore1", "BoreSave"], ["Bore2", "BoreSave2"]]:
		(_part(pair[0]) as EncounterZone).completed.connect(func() -> void:
			if (_part(pair[1]) as Checkpoint).used:
				keep_progress())
	for lamp: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		for i in PLACES.size():
			if healed[i] >= 1.0 and lamp.light and lamp.color == HOT and lamp.global_position.distance_to(PLACES[i].at) < PLACES[i].reach * 1.1:
				lamp.light.light_color = BLUE
	_make_lamps()
	escort = FeverEscort.new()
	escort.name = "Escort"
	escort.level = self
	escort.spots = [[Vector3(0, -7, -224), 12.0, Vector3(-3, -7, -218)], [Vector3(0, 0, 0), 34.0, Vector3(1, 0, 23)], [Vector3(-62, 4, 4), 17.0, Vector3(-55, -1, 9)], [Vector3(-62, 28, 4), 14.0, Vector3(-70, 26, 9)],
		[Vector3(-30, -15, -70), 24.0, Vector3(-27, -15, -60)], [Vector3(50, -2.9, 10), 13.0, Vector3(47, -2.9, 12)], [Vector3(29, -5, -57), 20.0, Vector3(29, -5.2, -48.5)], [Vector3(2, 0, -52), 16.0, Vector3(0, 0, -42)]]
	add_child(escort)
	_bring_biscuit()
	_kin()
	if Game.flag(&"l4_gate"):
		_show_gate()
	if rig:
		rig.through.connect(func() -> void: (_part("LastRing") as FeverValve).shut())
	if Game.flag(&"l4_bore") and rig:
		rig.start(rig.distance(player.global_position) + rig.lead)

func _hook(id: StringName, what: Callable) -> void:
	var t: TriggerVolume = _part(id)
	if t:
		t.player_entered.connect(func(_p: Player) -> void: what.call())

# ---- the wardens ---------------------------------------------------------

## How far below its place each of the four is drawn asleep, so that the folded limbs rest on the skin of the floor. Measured there.
const LIES := {A = 0.02, B = 0.06, C = 0.065, D = 0.05}

func _kin() -> void:
	var truce: bool = Game.flag(&"warden_truce") == true
	for id: String in ["A", "B", "C", "D"]:
		var w: Warden = _part("Kin" + id)
		if not w:
			continue
		if truce and id in FeverEscort.NAMES:
			# After a reload they come anew. Where the host's still stand, the guest's stay with them: Coop.foes clears away the rest.
			if Coop.guest:
				escort.let_by(w)
			else:
				w.queue_free()
		elif truce:
			_tend(w, id)
		else:
			# For a guest who comes back it may be up already
			if w.model._frozen:
				w.model.curl_up(LIES[id])
			# Nobody is hunted here, least of all whoever waits in the court for the other
			if not Coop.guest:
				w.set_physics_process(false)
			w.damaged.connect(func(_h: Hit) -> void:
				if _met:
					return
				w.health = w.max_health
				_meet_together())
	if truce:
		await get_tree().physics_frame
		escort.bring_back()
	else:
		_hook(&"Meeting", _meet_together)

## Two stay behind and see to the wounds.
func _tend(w: Warden, id: String) -> void:
	w.patrol = _part("Tend" + id)
	w.dormant = false
	# After a reload nobody has woken the model yet
	w.model.freeze(false)
	w.model.release()

## Of two, whoever is first waits until the other has come into the court: nobody is fetched out of some other place for it.
func _meet_together() -> void:
	if _met or _asking or Coop.guest:
		return
	_asking = true
	var court := (_part("Meeting") as Node3D).global_position
	var told := false
	# Somebody has to be there: whoever waited may have left the game, and the other is somewhere else
	while not Coop.gathered(court, COURT) or Coop.active and Coop.nearest(court).global_position.distance_to(court) > COURT:
		var first := Coop.nearest(court)
		if first.global_position.distance_to(court) > COURT:
			_asking = false                      # gone away again
			return
		if not told and Coop.all_up():
			told = true
			Coop.tale.ask_to_wait(first)
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	_asking = false
	_meet()

func _meet() -> void:
	if _met or Story.in_cutscene or not player.alive:
		return
	_met = true
	var kin := {}
	for id: String in ["A", "B", "C", "D"]:
		var w: Warden = _part("Kin" + id)
		w.health = w.max_health
		w.set_physics_process(false)
		# Asleep, a model holds still and has no clip: it would glide in on stiff legs, and the bow would begin from nothing
		w.model.freeze(false)
		w.model.player.play(&"idle", 0.0)
		w.model.release()
		kin[id] = w
	var here := Vector3(0, 9.55, 74)
	player.velocity = Vector3.ZERO
	create_tween().tween_property(player, "global_position", here, 0.6)
	player.view.yaw = 0.0
	var other := Coop.partner_of(player)
	if other:
		other.place(Transform3D(Basis.IDENTITY, here + Vector3(1.5, 0, 0.9)))
	var scene: Cutscene = _part("WardenScene")
	# They close in while nobody dares to speak
	_walk(kin.A, here + Vector3(-2.2, 0, -3.4), here, 3.6, 0.6)
	_walk(kin.B, here + Vector3(2.9, 0, -3.0), here, 4.0, 0.9)
	_walk(kin.C, here + Vector3(-4.6, 0, -6.4), here, 4.2, 0.4)
	_walk(kin.D, here + Vector3(4.8, 0, -6.8), here, 4.4, 0.7)
	scene.line_spoken.connect(func(id: StringName) -> void:
		if id == &"ward_02":
			_strike.call_deferred(kin, here))
	await Story.cutscene(&"cs_warden")
	for id: String in kin:
		var w: Warden = kin[id]
		w.rotation.x = 0.0
		w.model.release()                        # out of the bow, however the scene ended
		w.set_physics_process(true)
		if id in FeverEscort.NAMES:
			escort.adopt(id, w)
		else:
			_tend(w, id)
	Game.set_objective("Go past the wardens into the hall")

func _walk(w: Warden, to: Vector3, look: Vector3, time: float, wait: float) -> void:
	var way := to - w.global_position
	var t := create_tween()
	t.tween_interval(wait)
	t.tween_callback(func() -> void: w.rotation.y = atan2(-way.x, -way.z))
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(w) and Story.in_cutscene:
			w.global_position = to - way * (1.0 - k)
			w.model.move(way.length() / time, get_process_delta_time()), 0.0, 1.0, time)
	t.tween_callback(func() -> void: Sfx.play(&"warden_idle", w.global_position))
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(w) and Story.in_cutscene:
			w.rotation.y = lerp_angle(w.rotation.y, atan2(-(look - to).x, -(look - to).z), k)
			w.model.move(0.0, get_process_delta_time()), 0.0, 1.0, 8.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)

## The fork is struck; the nearest answers, then bows; then the others.
func _strike(kin: Dictionary, here: Vector3) -> void:
	await get_tree().create_timer(2.4, false).timeout
	if not Story.in_cutscene:
		return
	Coop.tell(self, &"fork", here + Vector3(0.38, 1.7, -0.55))
	await get_tree().create_timer(1.7, false).timeout
	for id: String in ["A", "B", "D", "C"]:
		var w: Warden = kin[id]
		if not Story.in_cutscene or not is_instance_valid(w):
			return
		if id == "A":
			Sfx.play(&"warden_song", w.global_position)
		if w.model.has_clip(&"bow"):
			w.model.hold(&"bow")
		else:
			create_tween().set_trans(Tween.TRANS_SINE).tween_property(w, "rotation:x", -0.3 if id == "A" else -0.2, 1.5)
		await get_tree().create_timer(1.2 if id == "A" else 0.5, false).timeout

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"fork" and value is Vector3:
		var hand := Node3D.new()
		add_child(hand)
		hand.global_position = value
		FeverSound.once("fork", hand, 2.0, 14.0)
		if not Coop.guest:
			Fx.flash(hand.global_position, BLUE, 1.6, 5.0, 2.4)
		get_tree().create_timer(6.0, false).timeout.connect(hand.queue_free)

# ---- healing -------------------------------------------------------------

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	if id == &"puzzle_rhythm":                   # soothed, not burnt
		FeverSound.once("cure", self, 0.0, 60.0)
		Game.set_flag(&"l4_nursery")
	if id == &"l4_gate":
		_show_gate()
	if id == &"l4_lamps":
		_lay_out()
	for i in PLACES.size():
		if PLACES[i].flag == id:
			_heal(i)

## What the siege is fought with lies about the hall only once the last of the three is healed, or it is gone by the first fight.
func _lay_out() -> void:
	for t: Pickup in find_children("Siege*", "Pickup", true, false):
		t.visible = burnt() == 3
		t.process_mode = Node.PROCESS_MODE_INHERIT if t.visible else Node.PROCESS_MODE_DISABLED

## The gate's own bearing waits for this.
func _all_healed() -> void:
	if burnt() == 3:
		Game.set_flag(&"l4_healed")

func burnt() -> int:
	return int(Game.flag(&"l4_garden") == true) + int(Game.flag(&"l4_nursery") == true) + int(Game.flag(&"l4_canal") == true)

## It came down the rope behind Marlow. All it does is its own (people/biscuit); the level only gives it things to point at
## (play.py, group biscuit_spot) and keeps it out of the blood.
func _bring_biscuit() -> void:
	biscuit = (load("res://people/biscuit/biscuit.tscn") as PackedScene).instantiate()
	biscuit.position = player.global_position + player.global_basis.x * 1.4 + Vector3.UP * 0.1
	biscuit.rotation.y = player.global_rotation.y
	add_child(biscuit)
	biscuit.agent.navigation_layers = 5          # it jumps down where Marlow does

## Once the gate is open it is worth pointing at.
func _show_gate() -> void:
	var here := Marker3D.new()
	here.add_to_group(&"biscuit_spot")
	here.set_meta(&"flag", "l4_bore")
	add_child(here)
	here.global_position = Vector3(0, 0.4, -27.5)

func _mind_biscuit() -> void:
	var canal: FeverCanal = _part("Canal")
	var whose := biscuit.friend if is_instance_valid(biscuit.friend) else player
	var afloat := whose.motor.water != null or (canal and canal.rafts.any(func(c: FeverClot) -> bool: return whose in c.riders))
	if biscuit.following == afloat:
		biscuit.set_following(not afloat)

func _heal(i: int) -> void:
	var p: Dictionary = PLACES[i]
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		healed[i] = k
		_show_healing(), healed[i], 1.0, CURE)
	# The hot lights cool as it reaches them
	for lamp: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		var gap := lamp.global_position.distance_to(p.at)
		if lamp.light and lamp.color == HOT and gap < p.reach * 1.1:
			create_tween().tween_property(lamp.light, "light_color", BLUE if sin(lamp.global_position.x * 1.7) > -0.2 else Color("ff8468"), 3.0).set_delay(gap / p.reach * CURE * 0.6)
	escort.heal()
	if i < 3:
		_light_lamps()
		get_tree().create_timer(3.0, false).timeout.connect(func() -> void:
			_lay_out()
			_all_healed()
			if Game.flag(&"l4_lamps"):
				return                           # somebody stood in the hall already
			Game.set_objective(TO_HEAL[burnt()])
			keep_progress())

## Burning a node goes through the small ones round it.
func _scour(node: FeverNode) -> void:
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.faction == Enemy.PARASITE and e.global_position.distance_to(node.global_position) < 24.0:
			var hit := Hit.make(70.0, &"fire", player, e.global_position + Vector3.UP * 0.5, (e.global_position - node.global_position).normalized())
			hit.stagger = 300.0
			e.take_hit(hit)

## Three lamps over the gate, one for each node.
func _make_lamps() -> void:
	for i in 3:
		var m := MeshInstance3D.new()
		m.name = "GateLamp%d" % i
		var ball := SphereMesh.new()
		ball.radius = 0.34
		ball.height = 0.92
		ball.radial_segments = 20
		ball.rings = 12
		m.mesh = ball
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		m.position = Vector3((i - 1) * 2.7, 6.2 + (0.7 if i == 1 else 0.0), -28.9)
		var skin := StandardMaterial3D.new()
		skin.emission_enabled = true
		skin.roughness = 0.2
		m.material_override = skin
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.position.z = 0.8
		m.add_child(l)
		add_child(m)
		var from := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(m.position.x, m.position.y, -20), Vector3(m.position.x, m.position.y, -40), Layers.WORLD))
		if from:
			m.position = from.position + from.normal * 0.2
		_lamps.append(m)
	_light_lamps(true)

func _light_lamps(at_once := false) -> void:
	for i in _lamps.size():
		var c := BLUE if i < burnt() else Color("ff8a24")
		var skin: StandardMaterial3D = _lamps[i].material_override
		var l: OmniLight3D = _lamps[i].get_child(0)
		if at_once:
			skin.albedo_color = c * 0.4
			skin.emission = c
			skin.emission_energy_multiplier = 2.2
			l.light_color = c
			l.light_energy = 2.6
		else:
			var t := create_tween().set_parallel()
			t.tween_property(skin, "emission", c, 2.0)
			t.tween_property(l, "light_color", c, 2.0)

# ---- places --------------------------------------------------------------

func _on_zone(entered: Zone, first: bool) -> void:
	if not first:
		_say_again(entered)
	match String(entered.name):
		"Wound":
			rig.start()
		"Gardens", "Basin":
			if not Game.flag(&"l4_brood_said"):
				Game.set_flag(&"l4_brood_said")
				Story.direct(&"d4_brood")

## Zones say what to do once. Whoever turned back half-way still read about the place they had left.
func _say_again(entered: Zone) -> void:
	var healed_by: StringName = {Gardens = &"l4_garden", Nursery = &"l4_nursery", Dock = &"l4_canal", Basin = &"l4_canal"}.get(String(entered.name), &"")
	if healed_by and not Game.flag(healed_by):
		Game.set_objective(entered.objective)
	elif entered.name == &"Hall" and burnt() < 3:
		Game.set_objective(TO_HEAL[burnt()] if burnt() else entered.objective)

## Leaving a zone for one the player was inside all along.
func _out_of(p: Player, z: Zone) -> void:
	if zone != z or not Coop.mine(p):
		return
	for other: Zone in find_children("*", "Zone", true, false):
		if other != z and other.has_player() and (not Coop.active or other.overlaps_body(player)):
			other._entered(player)
			return

func _physics_process(delta: float) -> void:
	# Her breath holds up whoever lets go of the rope
	if player and player.global_position.z > 118.0 and player.velocity.y < -6.0:
		player.velocity.y = -6.0
	_wait -= delta
	if _wait > 0.0 or not player or not is_instance_valid(player) or not rig:
		return
	_wait = 0.25
	var at := player.global_position
	if at.y < -45.0:
		player.velocity = Vector3.ZERO
		player.global_position = _footing + Vector3.UP * 0.2
		player.reset_physics_interpolation()
	elif player.is_on_floor():
		_footing = at
	if not Coop.guest:
		_give_up()
		_call_the_last()
		_mind_biscuit()
	_siege()
	if Game.flag(&"l4_lamps"):             # one fight at a time: the pit stays quiet from now on
		var under := find_child("Underneath", true, false) as EncounterZone
		if under and not under.running:
			under.done = true
	# One may come back right here, and must see the hall first
	if not Coop.guest and burnt() == 3 and not Game.flag(&"l4_lamps") and not Game.is_busy() and _all_in_hall():
		# The longest fight of the level: a death in it costs only it
		if not Game.in_combat():
			keep_progress($Play/HallFloor)
		Game.set_flag(&"l4_lamps")
		Game.set_objective("Defend the hall until the gate opens")
	if Game.flag(&"l4_bore") and not Game.looking:
		_close_behind()

## Of two, whoever is in the hall first waits for the other: it is the longest fight there is.
func _all_in_hall() -> bool:
	var there := Coop.players().filter(func(p: Player) -> bool:
		return Vector2(p.global_position.x, p.global_position.z).length() < 28.0 and p.global_position.y > -2.0 and p.global_position.y < 16.0)
	var all := not there.is_empty() and (not Coop.together() or there.size() == 2 and Coop.all_up())
	if there.is_empty():
		_told_hall = false
	elif not all and not _told_hall and Coop.all_up():
		_told_hall = true
		Coop.tale.ask_to_wait(there[0])
	return all

## The ride, the slide and the bore carry the player away from a fight, and what crawls off the top of the garden falls to its floor. What is left of it would otherwise count as a fight for ever.
## So would whoever is behind a valve that has shut, in any fight.
func _give_up() -> void:
	for zone: EncounterZone in get_tree().get_nodes_in_group(&"encounter"):
		if not zone.running:
			continue
		var far: float = LEFT_BEHIND.get(String(zone.name), INF)
		for e: Enemy in zone._alive.duplicate():
			if is_instance_valid(e) and e.alive and (rig.distance(e.global_position) < _shut_at or Coop.players().all(func(p: Player) -> bool: return e.global_position.distance_to(p.global_position) > far)):
				e.queue_free()

## Once nobody else is coming, the last few come for the player instead of waiting on some petal until they are found.
## Whoever cannot get there is let in again nearby, where nobody is looking; the third time it is given up.
## The same goes for a fight in which nobody has taken part for a while, but then they are let in one at a time.
func _call_the_last() -> void:
	const FEW := 3
	const PATIENCE := 10.0
	for id: String in LEFT_BEHIND:
		var zone := find_child(id, true, false) as EncounterZone
		if not zone or not zone.running or zone._waiting or zone._pending > 0:
			continue
		var left := zone._alive.filter(func(e: Enemy) -> bool: return is_instance_valid(e) and e.alive)
		var last := zone.remaining() <= FEW and zone.wave + 1 >= zone.waves.size()
		_stalled[id] = 0.0 if left.any(_takes_part.bind(zone)) else _stalled.get(id, 0.0) + 0.25
		if not last and _stalled[id] < PATIENCE:
			continue
		for e: Enemy in left:
			if not e.is_hunting():
				zone._point_at_player(e, 0.0)
			var its: Array = _sulking.get_or_add(e.get_instance_id(), [0.0, 0, INF])
			var near := _nearest(e.global_position)
			var gap := e.global_position.distance_to(near)
			its[0] += 0.25
			if _takes_part(e, zone) or gap < its[2] - 2.0:
				its[0] = 0.0
				its[2] = gap
			if not zone.has_player():
				if its[0] >= PATIENCE * 1.5:
					e.queue_free()               # the player has gone on, and this one neither follows nor is seen
				continue
			if its[0] < PATIENCE or _watched(e.global_position):
				continue
			var door := _way_in(zone, near)
			if its[1] == 2:
				e.queue_free()
			elif door:
				its[0] = 0.0
				its[1] += 1
				its[2] = INF
				Sfx.play(door.cue, door.global_position, 3.0)
				e.velocity = Vector3.ZERO
				e.global_position = door.global_position + Vector3.UP * 0.05
				e.reset_physics_interpolation()
				zone._point_at_player(e, 0.25)
				if not last:
					_stalled[id] = 0.0
					break

## Standing at some edge and looking down at the player is not taking part, unless it can spit from there and reach them.
func _takes_part(e: Enemy, zone: EncounterZone) -> bool:
	var spits := e is Spitter and e.flat_distance(_nearest(e.global_position)) < (e as Spitter)._spit.far
	return zone._in_play(e) and (spits or e.state != Enemy.State.HUNT or e.velocity.length() > 0.5)

func _nearest(at: Vector3) -> Vector3:
	var near := player.global_position
	for p in Coop.players():
		if p.alive and at.distance_to(p.global_position) < at.distance_to(near):
			near = p.global_position
	return near

## Either player has this place before their eyes.
func _watched(at: Vector3) -> bool:
	return Coop.watchers(get_viewport().get_camera_3d()).any(func(eye: Camera3D) -> bool: return EncounterZone._seen(eye, at))

## The nearest entrance on a floor that nobody is looking at; one floor up or down counts as much further. Whatever kinds it is kept for:
## a spitter from the gallery that never gets a shot comes in below.
func _way_in(zone: EncounterZone, at: Vector3) -> SpawnPoint:
	var best: SpawnPoint
	var least := INF
	for door: SpawnPoint in zone.find_children("*", "SpawnPoint", true, false):
		var gap := door.global_position.distance_to(at)
		if door.on_surface or gap < zone.min_distance or not EncounterZone._grounded(door) or _watched(door.global_position):
			continue
		gap += 4.0 * absf(door.global_position.y - at.y)
		if gap < least:
			least = gap
			best = door
	return best

## While the gate lets go, nobody in the hall loses interest: the player may be down the windpipe or up on the gallery.
func _siege() -> void:
	_siege_wait -= 0.25
	var zone := find_child("Hold", true, false) as EncounterZone
	if _siege_wait > 0.0 or Coop.guest or not zone or not zone.running:
		return
	_siege_wait = 5.0
	# The last few must not sulk on the gallery while the gate waits
	_few = _few + 5.0 if zone.remaining() == _count else 0.0
	_count = zone.remaining()
	for e: Enemy in zone._alive.duplicate():
		if not is_instance_valid(e) or not e.alive:
			continue
		var at := _nearest(e.global_position)
		if not e.is_hunting():
			e.told(at, randf_range(0.0, 1.0))
		# Wedged on some ledge, far off and unseen: it finds another way in
		var was: Vector3 = _held.get(e.get_instance_id(), Vector3.INF)
		_held[e.get_instance_id()] = e.global_position
		var brought := int(_few) % 30 == 20
		if _few >= 100.0 and _count <= 3 and e.global_position.distance_to(at) > 14.0 and not _watched(e.global_position):
			e.queue_free()                       # whatever keeps it away, the gate does not wait for ever
			continue
		if (e.global_position.distance_to(was) < 0.6 or brought) and e.global_position.distance_to(at) > 14.0 and not _watched(e.global_position):
			var door: Node3D = zone._entrance(e.id)
			if brought:
				door = _floor_entrance(zone, at)
			if door and door.global_position.distance_to(at) > 10.0:
				e.global_position = door.global_position + Vector3.UP * 0.2
				e.velocity = Vector3.ZERO
				e.reset_physics_interpolation()

## The nearest way in on the hall's floor that nobody is looking at.
func _floor_entrance(zone: EncounterZone, at: Vector3) -> Node3D:
	var best: Node3D
	for door: Node3D in zone.find_children("*", "Marker3D", true, false):
		var gap := door.global_position.distance_to(at)
		if door is SpawnPoint and not door.on_surface and door.global_position.y < 3.0 and gap > 10.0 and not _watched(door.global_position):
			if not best or gap < best.global_position.distance_to(at):
				best = door
	return best

## How near one has to come to a ring that has healed shut for it to part again.
const PARTS := 4.0

## Each machine shuts its own valves, and both go by whoever is furthest back. Nobody is kept from going back: a ring that has
## shut parts again for whoever comes up to it, and stays open until they are all well past it once more.
func _close_behind() -> void:
	var s := INF
	for p in Coop.players():
		s = minf(s, rig.distance(p.global_position))
	var shut := -1.0
	for id: String in CLOSING:
		var v: FeverValve = _part(id)
		if not v:
			continue
		var ring: float = rig.distance(v.global_position)
		if not v.want and Coop.players().any(func(p: Player) -> bool: return absf(rig.distance(p.global_position) - ring) < PARTS and p.global_position.distance_to(v.global_position) < v.radius + 3.0):
			v.unlock()
		if not v.want and v.open <= 0.0:
			shut = maxf(shut, ring)
		if v.want and s > CLOSING[id]:
			v.shut()
			for w: Warden in escort.living():
				if rig.distance(w.global_position) < ring + 2.0:
					escort.fetch(w)
	_shut_at = shut

func _end() -> void:
	if finished or not player.alive:
		return
	escort._update()
	finish()

func _show_healing() -> void:
	for m in _materials:
		m.set_shader_parameter(&"healed", healed)

func _process(delta: float) -> void:
	_ease_air(delta)
	_light_skin()
	for hairs in _cilia:
		hairs.set_shader_parameter(&"wind", FeverBreath.flow)

## The twenty nearest lights behind the tissue go to the shader; the far ones shrink away before they drop off the list.
func _light_skin() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or cam.global_position.distance_to(_lit_from) < 1.0:
		return
	_lit_from = cam.global_position
	if _lanterns.is_empty():
		for n in find_children("Lantern*", "Marker3D", true, false):
			_lanterns.append(n)
	var far := {}
	for n in _lanterns:
		far[n] = n.global_position.distance_to(_lit_from)
	_lanterns.sort_custom(func(a: Node3D, b: Node3D) -> bool: return far[a] < far[b])
	var list := []
	var last: float = far[_lanterns[20]] if _lanterns.size() > 20 else 999.0
	for i in 20:
		if i < _lanterns.size():
			var n := _lanterns[i]
			list.append(Vector4(n.global_position.x, n.global_position.y, n.global_position.z, n.get_meta(&"reach", 4.0) * smoothstep(last, last - 9.0, far[n])))
		else:
			list.append(Vector4(0, -900, 0, 0.01))
	for m in _materials:
		m.set_shader_parameter(&"lanterns", list)

## How sick the air is at a point: 1 in the heart of a sick place, 0 in the healthy ones.
func illness(at: Vector3) -> float:
	var worst := 0.0
	for i in PLACES.size():
		var p: Dictionary = PLACES[i]
		worst = maxf(worst, smoothstep(p.reach * 1.05, p.reach * 0.55, at.distance_to(p.at)) * (1.0 - healed[i]))
	return worst

func _ease_air(delta: float) -> void:
	var fx := WorldFx.current
	var cam := get_viewport().get_camera_3d()
	if not fx or not cam or not fx.environment:
		return
	var want := illness(cam.global_position)
	var to := want if _ill < 0.0 or fx.time < 0.3 else move_toward(_ill, want, delta * 0.4)
	if absf(to - _ill) < 0.001:
		return
	_ill = to
	WorldLook.blend(fx.environment.environment, WELL, ILL, _ill)
	for k: String in WELL:
		fx._live[k] = Color(WELL[k]).lerp(Color(ILL[k]), _ill).to_html(false) if WELL[k] is String else lerpf(WELL[k], ILL[k], _ill)
