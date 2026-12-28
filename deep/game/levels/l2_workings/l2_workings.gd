extends Level
# The Workings: fuses into the board, a lift with two journeys in it, drills and loads that can be let loose,
# and a few things that happen whether or not anybody is looking.

const SPURS: Array[StringName] = [&"east", &"timber", &"sump"]
const GRAPPLES: Array[StringName] = [&"GrappleEast", &"GrappleTimber", &"GrappleSump"]
## Nothing on foot is lower than this until the lift runs.
const DEEP := -10.9
## Height of the lift at which there is time left for a line before it stops.
const SPEAKS := -11.0
## Whoever lives here stays asleep until somebody comes this near: a shot in the yard must not wake the far rooms.
const SLEEPERS := {
	&"FightSpitter": AABB(Vector3(-64, -2, 24), Vector3(31, 5.5, 28)),
	&"FightStalker": AABB(Vector3(-64, 3.6, 16), Vector3(32, 9, 25)),
	&"FightWarden": AABB(Vector3(29, -12, 76), Vector3(17, 9, 26)),
	&"FightTerrace": AABB(Vector3(38, 2.4, -34), Vector3(54, 14, 26)),
}
const COUNT_LEFT: Array[String] = ["", "Find one more fuse", "Find two more fuses"]
const LIFT := "Take the lift down"
const TANK_GRATE := preload("res://levels/l2_workings/tank_grate.gd")
## The cable car they came in, and where its button is.
const CAR := Transform3D(Basis(Vector3(-0.70710678, 0, 0.70710678), Vector3.UP, Vector3(-0.70710678, 0, -0.70710678)), Vector3(-21.9203, 11.8, -21.9203))
const CAR_STOP := "CheckCar"
const SUPPER := "Take the food hoist up to the Kettle or the lift down"
const MISSING: Array[String] = ["", "One fuse missing", "Two fuses missing", "Three fuses missing"]

@onready var lift: WorkingsLift = $Play/Lift
@onready var lever: Interactable = $Play/LiftLever
@onready var _lever_verb := lever.verb
@onready var board: Interactable = $Play/FuseBoardUse
@onready var foreman_fight: EncounterZone = $Play/FightForeman

var _bits: Array[Node3D] = []
var _drones := {}
var _leaving := false
var _show: WardenShow
var _footing := Vector3.ZERO
var _footing_wait := 0.0
## Where somebody stays on the rock of the Bore's wall, and for how long.
var _hollow := Vector3.ZERO
var _caught_for := 0.0
var _switchyard: Door
var _lull := 0.0
## The Switchyard door has shut itself on this visit already; after that it is the player's to open and close.
var _shut_once := false
## Two: the fight in the yard hangs on somebody lost in a corner, so its door stays open to all.
var _waived := false
var _hunters := true
var _still := {}
var _ways := LiftWays.new()
var _boss: Enemy
var _boss_at := Vector3.ZERO
var _boss_held := 0.0
var _boss_push := 0.0
var _asleep: Array[StringName] = []
var second_bell := 180.0
var _begun := false
## Fuses out at the last save on the way into the yard.
var _brought := 0

func _enter_tree() -> void:
	super()
	for part: String in ["LiftDeck"]:
		var deck := find_child(part, true, false) as Node3D
		if deck:
			# After a load the lift is already at the bottom: both keep their place on it, not in the yard
			deck.reparent.call_deferred(get_node("Play/Lift"), false)
	_car_up()
	# Come in for the first time, one reads the level's title, not the name of the place the car stands in
	if not Game.checkpoint_id:
		(get_node("Play/ZoneArrival") as Zone).announce = false

## The cable car goes back up to the Kettle, from a button outside on its corner post. One stands in it at the start and after a ride.
func _car_up() -> void:
	var stop := Checkpoint.new()
	stop.name = CAR_STOP
	stop.size = Vector3(2.2, 2.2, 2.6)
	stop.transform = CAR * Transform3D(Basis(), Vector3(0, 1.2, 0))
	var mark := Marker3D.new()
	mark.position = Vector3(0, -1.15, 0)
	stop.add_child(mark)
	# Not before _start(): a place reached already would do away with the level's title
	stop.set_physics_process.call_deferred(false)
	add_child(stop)
	var up := WayBack.new()
	up.name = "BackToKettle"
	up.to = &"kettle"
	up.arrive = "Play/StopCar"
	up.stop = CAR_STOP
	up.verb = "to go up to the Kettle"
	up.transform = CAR * Transform3D(Basis(), Vector3(1.33, 1.3, -1.785))
	add_child(up)

func _ready() -> void:
	# Before anybody is let in: a guest is told at once which of them answer
	_ways.setup(lift, foreman_fight, _all_aboard)
	add_child(_ways)
	_ways.set_physics_process(false)
	add_child(TANK_GRATE.new())
	super()

func _start() -> void:
	for plain: Node3D in find_children("Solid_*", "MeshInstance3D", true, false):
		plain.hide()
	WorldFx.current.beat.connect(_on_beat)
	Game.flag_changed.connect(_on_flag)
	_bits = [find_child("Bit1", true, false), find_child("Bit2", true, false)]
	lever.reparent(lift, false)
	lever.used.connect(_on_lever)
	lift.arrived.connect(_on_arrived)
	_ways.set_physics_process(true)
	board.used.connect(func(_p: Player) -> void: _fit())
	for i in 2:
		var rig: Switch = get_node("Play/SwitchRig%d" % (i + 1))
		rig.verb = _drill_verb(bool(Game.flag("l2_rig%d" % (i + 1))))
		rig.switched.connect(func(on: bool) -> void: rig.verb = _drill_verb(on))
	for side: String in ["North", "South"]:
		var pull: Interactable = get_node("Play/PullSkip" + side)
		var swing: SkipSwing = get_node("Play/Swing" + side)
		pull.used.connect(func(_p: Player) -> void: _drop(swing))
	way_out($Play/PumpWatch as TriggerVolume, _pump_scene, _pump_waits)
	# Whoever waited there for the other may have taken the fuse meanwhile, and the scene does not come in a fight
	if not Coop.guest:
		_fight(&"FightPump").completed.connect(_pump_scene)
	($Play/TankWatch as TriggerVolume).player_entered.connect(func(_p: Player) -> void: _tank())
	zone_entered.connect(_on_zone)
	_quiet_rooms()
	# The drills stand far from their switches: work for two. Each turns over once as its fight begins, so that both have seen it
	for i in 2:
		_fight([&"FightPit", &"FightTerrace"][i]).started.connect(_turn_over.bind(i))
	foreman_fight.completed.connect(func() -> void:
		lever.enabled = true
		keep_progress($Play/CheckFloor))
	_restore()
	get_node(CAR_STOP).set_physics_process(true)

func _turn_over(i: int) -> void:
	if not Coop.together() or not _bits[i] or Game.flag("l2_rig%d" % (i + 1)):
		return
	await get_tree().create_timer(1.6, false).timeout
	if Game.flag("l2_rig%d" % (i + 1)):
		return
	Sfx.play(&"foreman_rev", _bits[i].global_position, 3.0)
	Fx.burst(&"dust", _bits[i].global_position, Vector3.UP)
	var bit := _bits[i]
	var from := bit.basis
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_method(func(turn: float) -> void: bit.basis = from.rotated(Vector3.RIGHT, turn), 0.0, TAU, 1.5)

func _drill_verb(on: bool) -> String:
	return "Stop the drill" if on else "Start the drill"

func _quiet_rooms() -> void:
	# Scenes built before the switchyard was added have neither of these. Two have another gate in the culvert (pair_culvert.gd)
	var bolt := get_node_or_null("Play/CulvertBolt") as Interactable
	var door := get_node_or_null("Play/SwitchyardDoor") as Door
	if bolt:
		bolt.used.connect(func(_p: Player) -> void: Game.set_flag(&"l2_culvert"))
	if not door:
		return
	_switchyard = door
	_hunters = door.lets_hunters
	for id: StringName in [&"FightYard1", &"FightYard2"]:
		var fight := _fight(id)
		fight.started.connect(func() -> void:
			_waived = false
			door.seal(_in_switchyard(-0.4).is_empty() or not Coop.partner_of(player)))
		fight.completed.connect(func() -> void: door.seal(false))

func _restore() -> void:
	for i in 3:
		var fitted := bool(Game.flag("l2_fitted_" + SPURS[i]))
		_fuse(i).visible = fitted
	_label_board()
	for i in _fitted():
		WorldFx.current.set_power("leg%d" % (i + 1), true)
	_offer_grapple()
	# Once two could take a fuse before anybody here listened: it was in the save, and the board would not have it
	if _taken() > _fitted() and not Game.flag(&"l2_carrying"):
		Game.set_flag(&"l2_carrying")
	lever.enabled = lift.stop == 0 or foreman_fight.done
	_footing = player.global_position
	# Let in while the other rides, beside them or where they last stood: over the shaft, with nothing under it
	if Coop.guest and lift.stop < 2 and maxf(absf(_footing.x), absf(_footing.z)) < WorkingsLift.HALF + 0.3:
		_footing = LiftWays.LANDING + Vector3.UP * WorkingsLift.STOPS[int(_footing.y < DEEP - 10.0)]
		player.global_position = _footing + Vector3.UP * 0.1
		player.reset_physics_interpolation()
	_rouse(foreman_fight, false)
	# He may have noticed somebody before he was put to sleep: that would count as the fight begun, and nobody could begin it again
	foreman_fight.running = false
	for id: StringName in SLEEPERS:
		_asleep.append(id)
		_rouse(_fight(id), false)
	_begun = true
	_mark_hoist()

func _fight(id: StringName) -> EncounterZone:
	return get_node("Play/" + id) as EncounterZone

func _rouse(fight: EncounterZone, on: bool) -> void:
	fight.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	fight.visible = on
	# The sleeping still hear shots and their friends' cries, so they are taken off both lists.
	for e: Enemy in fight.find_children("*", "Enemy", true, false):
		if on:
			e.add_to_group(&"enemy")
			e.add_to_group(&"combatant")
			e.senses.setup(e)
			if e is Boss:
				_boss = e
		else:
			e.remove_from_group(&"enemy")
			e.remove_from_group(&"combatant")
			e.senses.close()

func _look_in() -> void:
	if Coop.guest:
		return
	for id: StringName in _asleep.duplicate():
		if Coop.players().any(func(p: Player) -> bool: return (SLEEPERS[id] as AABB).has_point(p.global_position)):
			_asleep.erase(id)
			_rouse(_fight(id), true)

## He is three times as wide as the paths allow for, and leans on the legs of the gantry when somebody is across it.
func _free_boss(delta: float) -> void:
	if not is_instance_valid(_boss) or not _boss.alive or not _boss.is_hunting():
		return
	if _boss_push > 0.0:
		_boss_push -= delta
		_boss.move_and_collide((_boss.global_position * Vector3(1, 0, 1)).normalized() * 3.0 * delta)
	elif _boss.global_position.distance_to(_boss_at) > 0.6 or _boss.global_position.distance_to(_nearest(_boss.global_position).global_position) < 5.0:
		_boss_at = _boss.global_position
		_boss_held = 0.0
	elif _boss.state != Enemy.State.STAGGER:
		_boss_held += delta
	if _boss_held > 3.0:
		_boss_held = 0.0
		_boss_push = 0.6

func _nearest(at: Vector3) -> Player:
	var near := player
	for p in Coop.players():
		if p.alive and (not near.alive or at.distance_to(p.global_position) < at.distance_to(near.global_position)):
			near = p
	return near

func _physics_process(delta: float) -> void:
	# Two begin when both are there. Until then nobody sleeps, and whoever lies deep counts as fallen.
	if not _begun:
		return
	_mind_the_edge(delta)
	_shut_out()
	_free_boss(delta)
	if lift.moving and lift.stop == 1 and lift.position.y < SPEAKS and not foreman_fight.done and Story.pending() == &"":
		_advise()
	lever.verb = _lever_verb if _all_aboard() else Coop.wait_for_them()
	for i in _bits.size():
		var bit := _bits[i]
		var on := bool(Game.flag("l2_rig%d" % (i + 1)))
		if bit and on:
			bit.rotate(Vector3.RIGHT, delta * 9.0)
		if bit and on != _drones.has(i):
			if on:
				_drones[i] = Sfx.loop(&"foreman_saw", bit)
				Fx.burst(&"dust", bit.global_position, Vector3.UP)
			else:
				if is_instance_valid(_drones[i]):
					_drones[i].queue_free()
				_drones.erase(i)
	if Coop.host and lift.stop == 1 and not lift.moving and not foreman_fight.running and not foreman_fight.done and not Story.in_cutscene and _all_below():
		if Coop.players().any(func(p: Player) -> bool: return p.alive and Vector2(p.global_position.x, p.global_position.z).length() > 7.0):
			_meet_foreman()

func _mind_the_edge(delta: float) -> void:
	var depth := _bottom()
	_footing_wait -= delta
	if _footing_wait > 0.0 and not _fallen(depth):
		return
	_footing_wait = 0.25
	_look_in()
	# One of them lost in a corner must not keep the way to the Sump shut. The guest knows of no fight, and is told by the host
	_lull = _lull + 0.25 if _switchyard and _switchyard.sealed and not Game.in_combat() and not Coop.guest else 0.0
	if _lull > 15.0:
		_switchyard.seal(false)
		_waived = true
	_mind_switchyard()
	if lift.stop < 2 and lift.carries(player):
		_footing = LiftWays.LANDING + Vector3.UP * WorkingsLift.STOPS[lift.stop]
	if lift.moving:
		return
	var tool := LineTool.of(player)
	if _fallen(depth) or _caught():
		# Whoever hangs on the Line has not fallen
		if player.alive and not (tool and tool.hanging):
			_climb_back()
	elif player.is_on_floor() and player.velocity.length() < 7.0:
		var floor_at := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, player.global_position)
		if floor_at.distance_to(player.global_position) < 0.7 and (floor_at.y > DEEP or absf(floor_at.y - WorkingsLift.STOPS[1]) < 6.0):
			# The mesh keeps a body's width from every edge; the player does not
			_footing = floor_at
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive:
			_unstick(e)
		if e.alive and e.global_position.y < depth:
			e.take_hit(Hit.make(9999.0, &"blast", null, e.global_position, Vector3.UP))

## Who is inside it, this far past its door.
func _in_switchyard(sill: float) -> Array:
	return Coop.players().filter(func(p: Player) -> bool:
		var here := _switchyard.to_local(p.global_position)
		return here.z <= sill and here.z >= -17.0 and absf(here.x) <= 12.5)

## With two, one can be inside when the fight in the yard begins. The door is never sealed on anybody: it shuts, and opens for them alone.
func _mind_switchyard() -> void:
	if not _switchyard or Coop.guest or not Coop.partner_of(player):
		return
	var fought := [&"FightYard1", &"FightYard2"].any(func(id: StringName) -> bool: return _fight(id).running)
	_switchyard.lets_hunters = _hunters and not fought
	var shut: bool = fought and not _waived and _in_switchyard(-0.4).is_empty()
	if fought and _switchyard.sealed != shut:
		_switchyard.seal(shut)

## Weapons stay down in the Switchyard, so its door shuts behind a player who is being followed, and pushes out whoever is on the sill.
func _shut_out() -> void:
	if not _switchyard or Coop.guest:
		return
	if _in_switchyard(-0.4).is_empty():
		_shut_once = false
	if _shut_once or not _switchyard.is_open or _in_switchyard(-1.3).is_empty():
		return
	var after := get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool:
		return e.alive and e.is_hunting() and e.hostile_to_player() and e.global_position.distance_to(_switchyard.global_position) < 12.0)
	if after.is_empty():
		return
	_shut_once = true
	for e: Enemy in after:
		if _switchyard.to_local(e.global_position).z < 1.0:
			e.global_position = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, _switchyard.to_global(Vector3(0, 0, 2.0))) + Vector3.UP * 0.1
			e.reset_physics_interpolation()
	_switchyard.close()

## Anything on foot below this has fallen: into the Bore, later into the hole in the lift floor, at last past the lift itself.
func _bottom() -> float:
	return DEEP if lift.stop == 0 else WorkingsLift.STOPS[lift.stop] - 3.0

## With the lift in the yard somebody may still be on its floor below, and with the lift down there somebody in the yard: whoever last stood
## up here has fallen once they are between the two.
func _fallen(depth: float) -> bool:
	var y := player.global_position.y
	if lift.stop == 2:
		return y < depth
	var floor_y := WorkingsLift.STOPS[1]
	return y < floor_y - 3.0 or y < DEEP and y > floor_y + 6.0 and _footing.y > DEEP - 10.0 and not lift.carries(player)

## The rough wall of the Bore has hollows that nobody walks or jumps out of. Whoever tries to get out of one for some seconds, off every
## path, has fallen as well. Not who only stands there: the arches are off the paths too, and a place to look round from.
func _caught() -> bool:
	var at := player.global_position
	if at.y > -3.0 or at.y < DEEP or Vector2(at.x, at.z).length() > 22.0 or Vector2(at.x - _hollow.x, at.z - _hollow.z).length() > 0.8 \
			or NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at).distance_to(at) < 1.5:
		_hollow = at
		_caught_for = 0.0
	if player.motor.input_vector().length() > 0.3:
		_caught_for += 0.25
	return _caught_for > 4.0

func _all_below() -> bool:
	return Coop.players().all(func(p: Player) -> bool: return p.global_position.y < WorkingsLift.STOPS[1] + 10.0)

## The lift is no part of the navigation mesh, and an enemy that has jumped on to it, or wedged itself in a corner,
## would keep a fight open for good. After a while in one place it is put back on the nearest walkable ground.
func _unstick(e: Enemy) -> void:
	var id := e.get_instance_id()
	var was: Array = _still.get(id, [Vector3.INF, 0.0])
	# A stalker hangs still on purpose
	if not e.is_hunting() or e is Boss or e is Stalker or e.global_position.distance_to(was[0]) > 0.6:
		_still[id] = [e.global_position, 0.0]
		return
	was[1] += 0.25
	if was[1] < 12.0:
		return
	_still.erase(id)
	var ground := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, e.global_position)
	if ground.distance_to(e.global_position) < 0.7:
		if e.senses.visible:
			return
		# On good ground already: a step towards the player clears whatever it is caught on
		ground = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, e.global_position.move_toward(player.global_position, 2.0))
	e.global_position = ground + Vector3.UP * 0.1
	e.reset_physics_interpolation()

## A fall into the Bore costs blood and puts you back where you last stood.
func _climb_back() -> void:
	player.velocity = Vector3.ZERO
	player.global_position = _footing + Vector3.UP * 0.1
	player.reset_physics_interpolation()
	Fx.shake(0.8, player.global_position, 6.0)
	# With two, who has too little left for this is put on the last firm floor instead: that is here, not the shelf below
	if player is CoopPlayer:
		(player as CoopPlayer).safe = player.global_position
	player.take_hit(Hit.make(25.0, &"fall", null, player.global_position + Vector3.UP, Vector3.UP))

# ---- fuses ---------------------------------------------------------------

func _fuse(i: int) -> Node3D:
	return find_child("Fitted%d" % i, true, false) as Node3D

func _fitted() -> int:
	return SPURS.reduce(func(n: int, s: StringName) -> int: return n + int(bool(Game.flag("l2_fitted_" + s))), 0)

func _label_board() -> void:
	board.enabled = _fitted() < 3
	board.locked_text = MISSING[3 - _fitted()]

## Whoever slipped into the Switchyard with a fight still on is not followed down to the Sump, or met by it at every reload.
func _quit_yard() -> void:
	# Somebody may still be out there, in the middle of it
	if Coop.players().size() > 1 and _in_switchyard(-0.4).size() < Coop.players().size():
		return
	for id: StringName in [&"FightYard1", &"FightYard2"]:
		var fight: EncounterZone = get_node("Play/" + id)
		if fight.running:
			fight.load_state(true)
			fight.running = false
			_switchyard.seal(false)

func _taken() -> int:
	return SPURS.reduce(func(n: int, s: StringName) -> int: return n + int(bool(Game.flag("l2_fuse_" + s))), 0)

## Guest: the host has put a fuse in.
func _see_fitted(id: StringName) -> void:
	for i in 3:
		if id == StringName("l2_fitted_" + SPURS[i]) and not _fuse(i).visible:
			_fuse(i).show()
			Fx.burst(&"sparks", board.use_point(), Vector3.BACK)
			WorldFx.current.set_power("leg%d" % _fitted(), true, 2.5, board.global_position)
	_label_board()

func _on_flag(id: StringName, value: Variant) -> void:
	if value and Coop.guest and String(id).begins_with("l2_fitted_"):
		_see_fitted(id)
	if id == &"puzzle_switchyard" and value:
		(hud as Hud).notice("The incline is clear. The Sump is open")
		_quit_yard()
	if not value or not String(id).begins_with("l2_fuse_"):
		return
	Game.set_flag(&"l2_carrying")
	Game.set_objective("Take the fuse to the lift" if _taken() < 3 else "Take the last fuse to the lift")
	_offer_grapple()

## The hook waits behind whichever job is finished second.
func _offer_grapple() -> void:
	for id in GRAPPLES:
		var hook := get_node_or_null("Play/" + id) as Pickup
		if hook:
			hook.enabled = _taken() >= 2
			hook.visible = hook.enabled

func _fit() -> void:
	var alone: bool = Game.flag(&"l2_fuse_sump") and not Game.flag(&"l2_fitted_sump")
	for i in 3:
		if Game.flag("l2_fuse_" + SPURS[i]) and not Game.flag("l2_fitted_" + SPURS[i]):
			Game.set_flag("l2_fitted_" + SPURS[i])
			_fuse(i).show()
			Sfx.play(&"switch", board.global_position)
			Fx.burst(&"sparks", board.use_point(), Vector3.BACK)
			WorldFx.current.set_power("leg%d" % _fitted(), true, 2.5, board.global_position)
			Sfx.play(&"power_up", board.global_position, 3.0)
	Game.set_flag(&"l2_carrying", false)
	_label_board()
	if _fitted() == 3:
		Game.set_flag(&"l2_power")
		Game.set_objective(LIFT)
		Fx.shake(0.3, board.global_position, 30.0)
		_ring_for_supper()
	else:
		Game.set_objective(COUNT_LEFT[3 - _fitted()])
		# The other two fuses have a checkpoint each by the board
		if alone:
			keep_progress($Play/CheckFitEast)

# ---- supper --------------------------------------------------------------

## The hoist's bell, once there is nothing left to do up here but leave: home is up there, and after the lift it is a long way off.
## Nobody has to go: it rings twice, some minutes apart, and then stays quiet. Flags: l2_supper once it has rung, l2_supper_twice, l2_supped once somebody has been up, or has taken the lift instead.
func _mark_hoist() -> void:
	var hoist := get_node_or_null("Play/KettleHoist") as Interactable
	if not hoist:
		return
	var mark := ObjectiveMarker.new()
	mark.name = "BearingHoist"
	mark.when_flag = &"l2_supper"
	mark.until_flag = &"l2_supped"
	add_child(mark)
	mark.global_position = hoist.global_position
	if Game.flag(&"l2_supped") and Game.objective == SUPPER:
		Game.set_objective(LIFT)
	elif Game.flag(&"l2_power") and lift.stop == 0:
		_ring_for_supper()

func _ring_for_supper() -> void:
	if Coop.guest or Game.flag(&"l2_supped") or not Game.has_level(&"kettle"):
		return
	for turn in range(2 if Game.flag(&"l2_supper_twice") else 1 if Game.flag(&"l2_supper") else 0, 2):
		var left := second_bell if turn else 0.0
		var calm := 0.0
		while left > 0.0 or calm < 3.0:
			await get_tree().create_timer(0.5, false).timeout
			if not is_inside_tree() or Game.flag(&"l2_supped"):
				return
			calm = 0.0 if Game.in_combat() or Story.in_cutscene else calm + 0.5
			left -= 0.5
		if turn:
			Game.set_flag(&"l2_supper_twice")
		else:
			Game.set_flag(&"l2_supper")
			Game.set_objective(SUPPER)
		keep_progress()
		Coop.tell(self, &"supper")

func coop_told(what: StringName, _value: Variant) -> void:
	if what != &"supper":
		return
	var hoist := get_node("Play/KettleHoist") as Node3D
	for i in 3:
		var ring := HouseSound.play(&"desk_bell", hoist, 6.0)
		if ring:		# across the whole yard
			ring.unit_size = 10.0
			ring.max_distance = 90.0
		await get_tree().create_timer(0.45, false).timeout

func _supped() -> void:
	Game.set_flag(&"l2_supped")
	Game.set_objective(LIFT)

func _on_zone(entered: Zone, first: bool) -> void:
	if entered.name == "ZoneYard":
		if first:
			Game.set_objective("Find three fuses for the lift")
		# With a fuse in hand everything done for it is at stake, and the yard is about to be fought for
		if Game.flag(&"l2_carrying") and _brought != _taken():
			_brought = _taken()
			keep_progress($Play/CheckOffice)
		if _taken() == 1:
			($Play/FightYard1 as EncounterZone).start()
		elif _taken() >= 2:
			($Play/FightYard2 as EncounterZone).start()

# ---- lift ----------------------------------------------------------------

## Two ride together. One who has fallen is waited for as well, on the lift too: help them up first.
func _all_aboard() -> bool:
	return not Coop.partner_of(player) or Coop.all_up() and Coop.players().all(func(p: Player) -> bool: return lift.carries(p))

func _on_lever(_player: Player) -> void:
	if lift.moving:
		return
	if not _all_aboard():
		Sfx.play(&"ui_deny", lever.use_point())
		return
	if lift.stop == 0:
		Game.set_flag(&"l2_riding")
		_supped()
		lever.enabled = false
		lift.go(1)
	elif foreman_fight.done:
		lever.enabled = false
		lift.go(2)
		_leave()

func _on_arrived(stop: int) -> void:
	if stop == 0:
		Game.set_flag(&"l2_riding", false)
		lever.enabled = true
		if _ways.came_up():
			Game.set_objective("Take the lift down")
			keep_progress($Play/CheckBridge)
	elif stop == 1 and foreman_fight.done:
		Game.set_flag(&"l2_riding")
		lever.enabled = true
		keep_progress($Play/CheckFloor)
	elif stop == 1:
		Game.set_flag(&"l2_riding")
		Game.set_objective("Find a way further down")
		# Kept now: the fight starts within a few steps. It patches up only the first time
		if ($Play/CheckFloor as Checkpoint).used:
			keep_progress($Play/CheckFloor)
		else:
			_keep($Play/CheckFloor)
		_advise()

## Nobody is told to use what they did not find. Said on the last of the way down, for on the floor there is a scene within three
## steps, and then a fight. Asked for again down there, in case something else was being said; nothing is ever said twice.
func _advise() -> void:
	var id := &"d2_boss" if Game.loadout.has_weapon(&"grapple") else &"d2_boss_bare"
	if id == &"d2_boss" and Coop.together() and Story.line("direct", &"d2_boss_two"):
		id = &"d2_boss_two"
	if Story.line("direct", id):
		Story.direct(id, true)

func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	await get_tree().create_timer(2.0, false).timeout
	await Story.cutscene(&"cs_lift")
	finish()

# ---- the lift floor ------------------------------------------------------

func _meet_foreman() -> void:
	foreman_fight.running = true
	_rouse(foreman_fight, true)
	if not Game.flag(&"l2_met_foreman"):
		Game.set_flag(&"l2_met_foreman")
		await Story.cutscene(&"cs_foreman")
	foreman_fight.running = false
	foreman_fight.start()
	for child in foreman_fight.get_children():
		if child is Boss:
			(child as Boss).wake()
			(child as Boss).told(_nearest(child.global_position).global_position, 0.1)

func _drop(swing: SkipSwing) -> void:
	if swing.ready_to_swing():
		swing.release()
	else:
		Sfx.play(&"ui_deny", player.global_position)

# ---- things to see -------------------------------------------------------

func _pump_waits() -> bool:
	return not (Game.flag(&"l2_pump_seen") or Story.in_cutscene or Game.in_combat())

func _pump_scene() -> void:
	if not _pump_waits() or not player.alive:
		return
	Game.set_flag(&"l2_pump_seen")
	var fx := WorldFx.current
	fx.beating = false
	var scene: Cutscene = $Play/ScenePump
	# The beat falls in the silence after the tag has been read out
	scene.line_spoken.connect(func(id: StringName) -> void:
		if id != &"pump_04":
			return
		var said: Array = Story.script_data.cutscenes.cs_pump_four.filter(func(l: Dictionary) -> bool: return l.id == String(id))
		fx.beating = true
		fx.since = fx.interval - Story.voice_length(id, said[0].text) - 1.9)
	await Story.cutscene(&"cs_pump_four")
	fx.beating = true
	if not Game.in_combat():
		_keep($Play/CheckPump)

## Leaving the level cuts a scene short, and what waited for its end then runs: a load must not save.
func _keep(checkpoint: Checkpoint) -> void:
	if await Coop.until_up() and not Game._busy:
		checkpoint.activate()

func _tank() -> void:
	if Game.flag(&"l2_tank_seen") or _show:
		return
	Game.set_flag(&"l2_tank_seen")
	_show = WardenShow.new()
	add_child(_show)
	_show.begin(self)

func _on_beat(strength: float) -> void:
	var depth := player.global_position.y
	Sfx.play(&"thump_far" if depth > -4.0 else (&"thump_mid" if depth > -20.0 else &"thump_near"), player.global_position + Vector3.DOWN * 12.0, linear_to_db(0.5 + strength))
