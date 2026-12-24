extends Level
# The Workings: fuses into the board, a lift with two journeys in it, drills and loads that can be let loose,
# and a few things that happen whether or not anybody is looking.

const SPURS: Array[StringName] = [&"east", &"timber", &"sump"]
const GRAPPLES: Array[StringName] = [&"GrappleEast", &"GrappleTimber", &"GrappleSump"]
const COUNT_LEFT: Array[String] = ["", "One more fuse", "Two more fuses"]

@onready var lift: WorkingsLift = $Play/Lift
@onready var lever: Interactable = $Play/LiftLever
@onready var board: Interactable = $Play/FuseBoardUse
@onready var foreman_fight: EncounterZone = $Play/FightForeman

var _bits: Array[Node3D] = []
var _drones := {}
var _leaving := false
var _show: WardenShow

func _enter_tree() -> void:
	super()
	for part: String in ["LiftDeck"]:
		var deck := find_child(part, true, false) as Node3D
		if deck:
			deck.reparent.call_deferred(get_node("Play/Lift"), true)

func _start() -> void:
	for plain: Node3D in find_children("Solid_*", "MeshInstance3D", true, false):
		plain.hide()
	WorldFx.current.beat.connect(_on_beat)
	Game.flag_changed.connect(_on_flag)
	_bits = [find_child("Bit1", true, false), find_child("Bit2", true, false)]
	lever.reparent(lift, true)
	lever.used.connect(_on_lever)
	lift.arrived.connect(_on_arrived)
	board.used.connect(func(_p: Player) -> void: _fit())
	for side: String in ["North", "South"]:
		var pull: Interactable = get_node("Play/PullSkip" + side)
		var swing: SkipSwing = get_node("Play/Swing" + side)
		pull.used.connect(func(_p: Player) -> void: _drop(swing))
	($Play/PumpWatch as TriggerVolume).player_entered.connect(func(_p: Player) -> void: _pump_scene())
	($Play/TankWatch as TriggerVolume).player_entered.connect(func(_p: Player) -> void: _tank())
	zone_entered.connect(_on_zone)
	foreman_fight.completed.connect(func() -> void: lever.enabled = true)
	_restore()

func _restore() -> void:
	for i in 3:
		var fitted := bool(Game.flag("l2_fitted_" + SPURS[i]))
		_fuse(i).visible = fitted
	for i in _fitted():
		WorldFx.current.set_power("leg%d" % (i + 1), true)
	_offer_grapple()
	lever.enabled = lift.stop == 0 or foreman_fight.done

func _physics_process(delta: float) -> void:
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
	if lift.stop == 1 and not lift.moving and not foreman_fight.running and not foreman_fight.done and not Story.in_cutscene:
		if player.alive and Vector2(player.global_position.x, player.global_position.z).length() > 7.0:
			_meet_foreman()

# ---- fuses ---------------------------------------------------------------

func _fuse(i: int) -> Node3D:
	return find_child("Fitted%d" % i, true, false) as Node3D

func _fitted() -> int:
	return SPURS.reduce(func(n: int, s: StringName) -> int: return n + int(bool(Game.flag("l2_fitted_" + s))), 0)

func _taken() -> int:
	return SPURS.reduce(func(n: int, s: StringName) -> int: return n + int(bool(Game.flag("l2_fuse_" + s))), 0)

func _on_flag(id: StringName, value: Variant) -> void:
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
	for i in 3:
		if Game.flag("l2_fuse_" + SPURS[i]) and not Game.flag("l2_fitted_" + SPURS[i]):
			Game.set_flag("l2_fitted_" + SPURS[i])
			_fuse(i).show()
			Sfx.play(&"switch", board.global_position)
			Fx.burst(&"sparks", board.use_point(), Vector3.BACK)
			WorldFx.current.set_power("leg%d" % _fitted(), true, 2.5, board.global_position)
			Sfx.play(&"power_up", board.global_position, 3.0)
	Game.set_flag(&"l2_carrying", false)
	if _fitted() == 3:
		Game.set_flag(&"l2_power")
		Game.set_objective("Take the lift down")
		Fx.shake(0.3, board.global_position, 30.0)
	else:
		Game.set_objective(COUNT_LEFT[3 - _fitted()])

func _on_zone(entered: Zone, _first: bool) -> void:
	if entered.name == "ZoneYard":
		if _taken() == 1:
			($Play/FightYard1 as EncounterZone).start()
		elif _taken() >= 2:
			($Play/FightYard2 as EncounterZone).start()

# ---- lift ----------------------------------------------------------------

func _on_lever(_player: Player) -> void:
	if lift.moving:
		return
	if lift.stop == 0:
		Game.set_flag(&"l2_riding")
		lever.enabled = false
		lift.go(1)
	elif foreman_fight.done:
		lever.enabled = false
		lift.go(2)
		_leave()

func _on_arrived(stop: int) -> void:
	if stop == 1:
		Game.set_objective("Find a way further down")
		Story.direct(&"d2_boss")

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
	await Story.cutscene(&"cs_foreman")
	foreman_fight.running = false
	foreman_fight.start()
	for child in foreman_fight.get_children():
		if child is Boss:
			(child as Boss).wake()
			(child as Boss).told(player.global_position, 0.1)

func _drop(swing: SkipSwing) -> void:
	if swing.ready_to_swing():
		swing.release()
	else:
		Sfx.play(&"ui_deny", player.global_position)

# ---- things to see -------------------------------------------------------

func _pump_scene() -> void:
	if Game.flag(&"l2_pump_seen") or Story.in_cutscene or Game.in_combat():
		return
	Game.set_flag(&"l2_pump_seen")
	var fx := WorldFx.current
	fx.beating = false
	var scene: Cutscene = $Play/ScenePump
	# The beat falls in the silence after the tag has been read out
	scene.line_spoken.connect(func(id: StringName) -> void:
		if id == &"pump_04":
			fx.beating = true
			fx.since = fx.interval - Story.voice_length(id, Story.line("cutscenes", &"cs_pump_four").get("text", "The tag says eleven years.")) - 1.9)
	await Story.cutscene(&"cs_pump_four")
	fx.beating = true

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
