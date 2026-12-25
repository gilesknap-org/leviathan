extends Level
# Station Nine: three breakers in any order, the main switch, steam for the shaft door, then the way down.

const BREAKERS := {&"l1_dorms": "dorms", &"l1_shop": "shop", &"l1_tunnel": "tunnel"}

@onready var _world: WorldFx = $World

func _ready() -> void:
	# The kinder first level is for Story and Standard
	if Game.difficulty == Tuning.NIGHTMARE:
		(find_child("PumpFight") as EncounterZone).waves = ["skitter*4", "skitter*2, host*2", "host*2, skitter*3"]
		(find_child("CommonFight") as EncounterZone).waves = ["skitter*2, host"]
		(find_child("CheckGallery") as Checkpoint).restore_health = 0.0
	super()

func _start() -> void:
	Game.flag_changed.connect(_on_flag)
	zone_entered.connect(_on_zone)
	(find_child("CsPower") as Cutscene).line_spoken.connect(_on_power_line)
	_board(bool(Game.flag(&"l1_power")), 0.0)
	_waltz()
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

func _on_zone(entered: Zone, _first: bool) -> void:
	if entered.name == &"Reception" and not Game.flag(&"l1_inside"):
		Game.set_flag(&"l1_inside")
	elif entered.name == &"Canteen" and not Game.flag(&"l1_hub"):
		Game.set_flag(&"l1_hub")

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
		Game.set_objective("Go through the shaft door and follow the voice")
	elif flag == &"l1_lift":
		finish()

func _count() -> void:
	var on := BREAKERS.keys().filter(func(f: StringName) -> bool: return bool(Game.flag(f))).size()
	if on >= 2 and not Game.flag(&"l1_second"):
		Game.set_flag(&"l1_second")
	if on == 3:
		Game.set_flag(&"l1_breakers")
		Game.set_objective("Throw the main switch in the pump hall past the overlook")
	else:
		Game.set_objective("Throw %s" % ["two more breakers", "one more breaker"][on - 1])

## The lights walk away from the switch, through the whole station, and everything in it hears them.
func _power() -> void:
	_world.set_power("main", true, 7.0, player.global_position)
	_world.swap_look("station", "station_lit", 5.0)
	_board(true, 0.7)
	Sfx.play(&"power_up")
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
	(find_child("BoardOff") as Node3D).visible = not on
	(find_child("BoardOn") as Node3D).visible = on
	var handle: Node3D = find_child("MainSwitch").get_node("Model")
	if on and seconds:
		create_tween().set_trans(Tween.TRANS_BACK).tween_property(handle, "rotation:x", deg_to_rad(-120.0), seconds)
	elif on:
		handle.rotation.x = deg_to_rad(-120.0)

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
