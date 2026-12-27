extends Level
# Station Nine: three breakers in any order, the main switch, steam for the shaft door, then the way down.

const BREAKERS := {&"l1_dorms": "dorms", &"l1_shop": "shop", &"l1_tunnel": "tunnel"}
const PLACES := {&"l1_dorms": "dormitories", &"l1_shop": "workshop", &"l1_tunnel": "service tunnel"}
const SIEGES: Array[String] = ["CommonFight", "ShopFight", "HubAmbush", "TunnelFight", "PumpFight"]
const SIEGE_LOOK := 4.0
const THE_BOTTOM := -60.0
const SWITCH := Vector3(40, 1.4, -87.3)
## Seconds the main lever takes from the first pull until it is home, and how far round it goes, in degrees.
const LEVER := 1.0
const UP := 120.0

@onready var _world: WorldFx = $World

## By enemy: where it was, and for how long it has not left. By fight: how many are left, and since when.
var _held := {}
var _lull := {}

func _ready() -> void:
	# The kinder first level is for Story and Standard
	if Game.difficulty == Tuning.NIGHTMARE:
		(find_child("PumpFight") as EncounterZone).waves = ["skitter*4", "skitter*2, host*2", "host*2, skitter*3"]
		(find_child("CommonFight") as EncounterZone).waves = ["skitter*2, host"]
		find_child("InjectorHub").free()
		for check: Checkpoint in find_children("*", "Checkpoint", true, false):
			if check.name != &"CheckSafe":
				check.restore_health = 0.0
	else:
		# Whoever takes the dormitories first has only the spanner: no host then
		var common := find_child("CommonFight") as EncounterZone
		common.started.connect(func() -> void:
			if not Game.loadout.has_weapon(&"rivet_gun"):
				common.waves = PackedStringArray(["skitter*2"]))
	super()

func _start() -> void:
	Game.flag_changed.connect(_on_flag)
	zone_entered.connect(_on_zone)
	(find_child("CsPower") as Cutscene).line_spoken.connect(_on_power_line)
	var watch := Timer.new()
	watch.wait_time = SIEGE_LOOK
	watch.autostart = true
	watch.timeout.connect(_siege)
	add_child(watch)
	_board(bool(Game.flag(&"l1_power")), 0.0)
	_spanner()
	_first_bite()
	_waltz()
	if Game.looking:
		# Thrown long ago; now it leads back to the Kettle
		var way_on: Switch = $Play/LiftSwitch
		way_on.is_on = false
		way_on.spent = false
		way_on.verb = "to go down to the Kettle"
		way_on.used.connect(func(p: Player) -> void:
			p.set_control(false)
			Game.go_through(&"kettle", "Play/StopDoor", "Play/CheckLift"))
		var mark := ObjectiveMarker.new()
		mark.leads_to = &"kettle"
		way_on.add_child(mark)
	# A reload brings the lamps back without the show
	for flag: StringName in BREAKERS:
		if Game.flag(flag):
			_world.set_power(BREAKERS[flag], true)
	if Game.flag(&"puzzle_boiler"):
		_world.set_power("thaw", true)
	if Game.flag(&"l1_power"):
		_world.set_power("main", true)
		_world.swap_look("station", "station_lit", 0.1)
		if not Game.flag(&"l1_awake"):
			Game.set_flag(&"l1_awake")
	_mend()
	# Whoever comes back from a save stood in a zone before anybody listened
	if zone:
		_on_zone(zone, false)

## Come back by the lift, one steps out of it.
func _start_transform() -> Transform3D:
	if Game.looking and Game.checkpoint_id == "Play/CheckLift":
		return Transform3D(Basis(Vector3.UP, PI), Vector3(1.5, -23.95, -100.6))
	return super()

## Saves of two from before December 27: what was thrown while the other one was still loading stayed up, and nobody had counted it.
func _mend() -> void:
	if BREAKERS.keys().all(func(f: StringName) -> bool: return Game.flag(f)) and not Game.flag(&"l1_breakers"):
		(find_child("DoorBridge") as Door).open()
		_count()
	elif BREAKERS.keys().filter(func(f: StringName) -> bool: return bool(Game.flag(f))).size() == 2 and not Game.flag(&"l1_second"):
		_count()
	# By the lever as well: a chapter begun again may still have the flag from the last time
	if Game.flag(&"l1_lift") and (find_child("LiftSwitch") as Switch).is_on:
		finish()

## A fight ends with its last enemy, and the boiler door waits for the pump hall's: none may sulk, or wedge itself out of sight.
func _siege() -> void:
	if Coop.guest or Story.in_cutscene or not Coop.players().any(func(p: Player) -> bool: return p.alive):
		return
	for id: String in SIEGES:
		var zone := find_child(id, true, false) as EncounterZone
		if zone and zone.running:
			_press_on(zone)

func _press_on(zone: EncounterZone) -> void:
	# How many were left at the last look, and for how long that has not changed
	var past: Array = _lull.get(zone.name, [-1, 0.0])
	var lull: float = past[1] + SIEGE_LOOK if zone.remaining() == past[0] else 0.0
	_lull[zone.name] = [zone.remaining(), lull]
	for e: Enemy in zone._alive:
		if not is_instance_valid(e) or not e.alive:
			continue
		var at := Coop.nearest(e.global_position).global_position
		if not e.is_hunting():
			e.told(at, randf_range(0.0, 1.0))
		var was: Array = _held.get(e.get_instance_id(), [Vector3.INF, 0.0])
		var stays: float = was[1] + SIEGE_LOOK if e.global_position.distance_to(was[0]) < 1.5 else 0.0
		_held[e.get_instance_id()] = [was[0] if stays else e.global_position, stays]
		var lost := e.global_position.y < THE_BOTTOM
		if lost or (stays >= 12.0 or lull >= 40.0) and e.global_position.distance_to(at) > 8.0 and not Coop.watchers(get_viewport().get_camera_3d()).any(func(eye: Camera3D) -> bool: return EncounterZone._seen(eye, e.global_position)):
			e.global_position = zone._entrance(e.id).global_position + Vector3.UP * 0.2
			e.velocity = Vector3.ZERO
			e.reset_physics_interpolation()
			_held.erase(e.get_instance_id())

## The door to the canteen is jammed, and the spanner on the desk is what opens it.
func _spanner() -> void:
	if Game.loadout.has_weapon(&"spanner") or Game.flag(&"l1_hub"):
		Game.set_flag(&"l1_armed")
	Game.flag_changed.connect(func(flag: StringName, value: Variant) -> void:
		if flag == &"l1_armed" and value and not Game.flag(&"l1_hub") and not Game.flag(&"l1_door"):
			Game.set_objective("Lever open the canteen door"))

## The first skitter anybody meets, with a spanner fresh in hand: heard scratching through the wall, seen with
## its back turned, and in no hurry.
func _first_bite() -> void:
	var zone := find_child("WashroomBite", true, false) as EncounterZone
	if zone.done or Game.difficulty == Tuning.NIGHTMARE:
		return
	for e: Enemy in zone._alive:
		e.shy = 1.4
		e.slow_to_strike = 1.35
		var scratch := Timer.new()
		scratch.wait_time = 2.6
		scratch.autostart = true
		scratch.timeout.connect(func() -> void:
			if e.alive and not e.is_hunting() and e.global_position.distance_to(player.global_position) < 16.0:
				Sfx.play(&"pipe_scratch", e.global_position + Vector3.UP * 0.5, 2.0))
		e.add_child(scratch)

func _on_zone(entered: Zone, _first: bool) -> void:
	# Where somebody is says how far they have come, and which way to point them.
	var past: Array = {&"Reception": [&"l1_inside"], &"Canteen": [&"l1_hub"], &"Tunnel": [&"l1_sump"], &"Shaft": [&"l1_shaft"],
		&"Gallery": [&"l1_shaft", &"l1_gallery"], &"LiftStation": [&"l1_shaft", &"l1_gallery"]}.get(entered.name, [])
	for flag: StringName in past:
		if not Game.flag(flag) and (flag != &"l1_shaft" or Game.flag(&"puzzle_boiler")):
			Game.set_flag(flag)
			if flag == &"l1_inside" and not Game.flag(&"l1_armed"):
				Game.set_objective("Restore power to the winch")
	if entered.name == &"LiftStation" and not Game.flag(&"l1_lift"):
		Game.set_objective("Take the lift down")

func _on_flag(flag: StringName, value: Variant) -> void:
	if not value:
		return
	if BREAKERS.has(flag):
		_world.set_power(BREAKERS[flag], true, 2.0, player.global_position)
		_count()
		if flag == &"l1_shop":
			# Shows the short way back, and nothing is left waiting behind it
			(find_child("DoorBridge") as Door).open()
	elif flag == &"l1_power":
		_power()
	elif flag == &"puzzle_boiler":
		_world.set_power("thaw", true)
		# Or a fall in the shaft would cost the whole pump hall
		(find_child("CheckPumps") as Checkpoint).activate()
		Game.set_objective("Go through the shaft door and follow the voice")
	elif flag == &"l1_lift":
		finish()

func _count() -> void:
	var left := BREAKERS.keys().filter(func(f: StringName) -> bool: return not Game.flag(f))
	var on := 3 - left.size()
	if on >= 2 and not Game.flag(&"l1_second"):
		Game.set_flag(&"l1_second")
	if on == 3:
		Game.set_flag(&"l1_breakers")
		Game.set_objective("Throw the main switch in the pump hall past the shaft overlook")
	else:
		Game.set_objective("Throw the breakers (%d of 3). Still to do: %s" % [on, ", ".join(left.map(func(f: StringName) -> String: return PLACES[f]))])

## The lights walk away from the switch, through the whole station, and everything in it hears them.
func _power() -> void:
	_world.set_power("main", true, 8.0, SWITCH, LEVER)
	_world.swap_look("station", "station_lit", 6.0)
	_board(true, LEVER)
	# No knock until Marlow asks for quiet
	_world.since = -120.0
	await Story.cutscene(&"cs_power")
	_world.since = maxf(_world.since, 0.0)
	Game.set_objective("Hold the pump hall")
	Game.set_flag(&"l1_awake")

## "Listen." Then nothing, then the knock, on its own.
func _on_power_line(id: StringName) -> void:
	if id != &"power_03":
		return
	Music.set_state(&"silence")
	await get_tree().create_timer(Story.voice_length(id, "Listen.") + 0.55, false).timeout
	if _world.since < 0.0:
		_world.knock(1.0)

## The big switchboard: its handle and its two rows of lamps.
func _board(on: bool, seconds: float) -> void:
	var handle: Node3D = find_child("MainSwitch").get_node("Model")
	var lamps := func() -> void:
		(find_child("BoardOff") as Node3D).visible = not on
		(find_child("BoardOn") as Node3D).visible = on
	if on and seconds:
		# It sticks, and then it goes all at once
		var pull := create_tween()
		pull.tween_property(handle, "rotation:x", deg_to_rad(12.0), seconds * 0.55).set_trans(Tween.TRANS_SINE)
		pull.tween_property(handle, "rotation:x", deg_to_rad(UP), seconds * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pull.tween_callback(func() -> void:
			lamps.call()
			Sfx.play(&"spanner_hit_metal", SWITCH, -4.0)
			Sfx.play(&"power_up"))
		return
	lamps.call()
	if on:
		handle.rotation.x = deg_to_rad(UP)

## Somebody's gramophone, below the lift. Barely there from the platform; plain enough at the door.
func _waltz() -> void:
	var tune := AudioStreamPlayer3D.new()
	tune.stream = Sfx.looped(load("res://levels/l1_station/audio/waltz_far.ogg"))
	tune.unit_size = 4.0
	tune.max_distance = 22.0
	tune.volume_db = -5.0
	tune.bus = &"Sfx"
	find_child("Waltz").add_child(tune)
	tune.play()
