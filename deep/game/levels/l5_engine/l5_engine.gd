extends Level
# The Engine. The order of things: the membrane and the balcony, three feeds in any order, the Brood Mother, the bore,
# the silence, the rhythm, the answer, the way out, the Nellie. Flags l5_* carry it across a save.
# With two the host decides and tells(); what is seen and heard of it happens on both machines in coop_told().

## The last chance to look about is told by what there is to do.
const LAST_WORD := "Play the last word when you are ready to leave"
const LEFT: Array[String] = ["Shut off the three feed lines", "Shut off two more feed lines", "Shut off the last feed line", "Go down to the lower ring"]

const SEA := 132.0

## Set by the picture tool.
var viewing := false
var heart: EngineHeart
var bore: EngineBore
var pull: EnginePull
## Only with two.
var pair_pull: PairPull
var rhythm: EngineRhythm
var words: EngineWords
var escape: EngineEscape
var ending: EngineEnding
var brood: Brood
var bags: EngineBags
var fight: EncounterZone
var _allies: Array[Enemy] = []
var _leaving := false
## What it came to, as the host counted it when they went aboard.
var _figures: Array = []
var _quiet := 0.0
## Host: how far it is at the wound, for somebody who comes in the middle.
var _stage := &""
var _gathering := {}
## Of two: who has come up the last draught, whether one of them waits for the other, and whether this one has.
var _up: Array[int] = []
var _waiting_up := false
var _risen := false
## The walking map as built, and the part of it that all the fighting is on: see EngineWays.
var _whole: NavigationMesh
var _cave: NavigationMesh

func _enter_tree() -> void:
	super()
	if not _whole:
		_whole = ($Navigation as NavigationRegion3D).navigation_mesh
		_cave = EngineWays.cave(_whole)
	_lay_ways()

func _ready() -> void:
	LateWays.join(self)
	super()

func _lay_ways() -> void:
	var now := _cave if Game.flag(&"l5_seen") and not Game.flag(&"l5_answered") else _whole
	var region: NavigationRegion3D = $Navigation
	if region.navigation_mesh != now:
		region.navigation_mesh = now

func _start() -> void:
	for plain: Node3D in find_children("Solid_*", "MeshInstance3D", true, false):
		plain.hide()
	heart = $Play/TheHeart
	bore = $Play/TheBore
	pull = $Play/ThePull
	rhythm = $Play/TheCollar
	words = $Play/Words
	escape = $Play/TheEscape
	ending = $Play/EndingStage
	fight = $Play/BroodFight
	pull.setup(bore)
	# Also begun again alone while the other is away: they may come back, and both need the same grips then
	if Coop.active:
		pair_pull = PairPull.new()
		pair_pull.one = not Coop.paired
		pair_pull.name = "PairPull"
		pair_pull.pull = pull
		pair_pull.position = pull.position
		pull.get_parent().add_child(pair_pull)
	Coop.tale.readied.connect(_tell_newcomer)
	Coop.tale.readied.connect(_ask_again)
	Coop.partner_left.connect(_ask_again)
	Story.cutscene_finished.connect(func(id: StringName) -> void:
		if Coop.guest and id == &"cs_ending" and (_leaving or Game.flag(&"l5_out")):
			_last_picture())
	heart.cracked.connect(_crack_shell)
	Game.flag_changed.connect(_on_flag)
	zone_entered.connect(_on_zone)
	WorldFx.current.beat.connect(_on_beat)
	for lever: Interactable in [$Play/StampLever, $Play/StampLeverTop]:
		lever.used.connect(func(_p: Player) -> void: ($Play/Stamps as EngineStamps).run())
	($Play/LoaderLever as Interactable).used.connect(func(_p: Player) -> void: ($Play/Loader as EngineLoader).start())
	($Play/RingWatch as TriggerVolume).player_entered.connect(func(_p: Player) -> void: _wake_brood())
	($Play/WoundWatch as TriggerVolume).player_entered.connect(func(_p: Player) -> void: _at_the_wound())
	($Play/LastDraught as EngineLift).caught.connect(_last_draught)
	($Play/RopeUse as Interactable).used.connect(func(_p: Player) -> void: _aboard())
	($Play/RopeUse as Interactable).takes_all = true
	pull.started.connect(func() -> void: Music.set_state(&"silence"))
	pull.free.connect(_pulled)
	rhythm.struck.connect(_on_stroke)
	rhythm.kept.connect(_kept)
	words.turned.connect(_on_word)
	words.finished.connect(func() -> void:
		if not Coop.guest:
			_said_go())
	fight.started.connect(_brood_seen_awake)
	_find_brood()
	if not Game.flag(&"l5_brood_dead"):
		for id: String in ["Trunk", "Shell"]:
			EngineStill.stand_in(find_child(id, true, false))
	# Whoever waits in one place does not hear every shot fired in another: one rivet in the gallery used to wake four fights
	for resident: Enemy in find_children("*", "Enemy", true, false):
		if resident.get_parent() is EncounterZone and resident != brood:
			resident.senses.hearing *= 0.4
	add_child(EngineRest.new())
	_restore()
	# Let in during the last fight: it began here before anyone listened
	if Coop.guest and fight.running:
		_brood_seen_awake()
	EngineStones.dress(self)
	_thin_daylight()
	var bearings := EngineBearings.new()
	add_child(bearings)
	bearings.setup(self)
	if viewing:
		ending.show.call_deferred()

## The daylight down the blowhole stood in the hall of the arches like a pillar, with straight sides, and hid the upper ribs. Now it fades towards
## its sides and shows a good third as strongly in the air. The softer edge takes light off the stone too, and the energy gives that back.
## The warm lamp that hangs in it made a ball of haze of its own. A fixture has no setting for its edge.
func _thin_daylight() -> void:
	for lamp: LightFixture in get_tree().get_nodes_in_group(&"light_fixtures"):
		if lamp.kind == "shaft" and lamp.global_position.distance_to(Vector3(-66, 166, -174)) < 1.0:
			lamp.base_energy *= 1.6
			lamp._show(lamp.level)
			lamp.light.light_volumetric_fog_energy = 0.5
			(lamp.light as SpotLight3D).spot_angle_attenuation = 0.12
		elif lamp.kind == "fill" and lamp.global_position.distance_to(Vector3(-66, 140, -174)) < 1.0:
			lamp.light.light_volumetric_fog_energy = 0.18

func _restore() -> void:
	if Game.flag(&"l5_answered"):
		_stage = &"out"
		heart.already_well()
		bore.gone()
		_hide(["Trunk", "Shell"])
		WorldFx.current.interval = 9.0
		if Game.flag(&"l5_out"):
			ending.prepare()
			_nobody_left()
			_open_air()
			_ashore()
			return
		_nobody_left()
		_run(clampf(EngineEscape.due(player.global_position.y - 6.0), 0.0, 160.0))
		return
	if Game.flag(&"l5_last_word"):
		_back_to_the_last_word()
		return
	# Put back on the balcony, the zone has spoken before anyone here listened
	if zone and zone.name == &"Balcony" and not Game.flag(&"l5_seen"):
		_first_sight()
	heart.ease_pace(true)
	if Game.flag(&"l5_brood_dead"):
		_hide(["Shell"])
		heart.bare_wound(true)
		if Game.flag(&"l5_pulled"):
			_still_silent()
		else:
			bore.still()
			if Game.flag(&"l5_told"):
				_may_pull()
			else:
				Game.set_objective("Go to the wound")
	elif heart.feeds_shut() == 3:
		bore.still()
	if Game.flag(&"warden_truce"):
		_call_allies("ShelfAlly", $Play)

## Saved when only GO was left to be said: nothing beats, and it stays so for as long as they like.
func _back_to_the_last_word() -> void:
	_stage = &"words"
	_hide(["Shell"])
	heart.bare_wound(true)
	bore.gone()
	heart.stop()
	_hush(true)
	_nobody_left()
	words.begin(EngineWords.ORDER.size() - 1)
	Game.set_objective(LAST_WORD)

## Come back to with the bore out and nothing said yet: she is as still as she was.
func _still_silent() -> void:
	_nobody_left()
	bore.gone()
	heart.stop()
	_hush(true)
	if Coop.guest:
		return                                   # hears from the host how far it has come: _tell_newcomer()
	if Game.flag(&"l5_kept"):
		_chimes()
	else:
		_collar()

func _hide(ids: Array) -> void:
	for id: String in ids:
		(find_child(id, true, false) as Node3D).hide()

func _on_zone(next: Zone, first: bool) -> void:
	# Not only the first time: the two may have gone away again before both were there
	if next.name == &"Balcony" and (first or Coop.active) and not Game.flag(&"l5_seen"):
		_first_sight()

func _first_sight() -> void:
	if Coop.guest or not await _both_at(&"sight", func() -> bool: return Coop.gathered(player.global_position, 12.0)):
		return
	Game.set_flag(&"l5_seen")
	Music.set_state(&"silence")
	await Story.cutscene(&"cs_heart")
	Game.set_objective("Find a way to the bore")
	# The lookout saved a step before this scene; without this a death in the yard would bring it back
	# (of two, whoever leads this game need not have stood on the balcony itself)
	if Coop.active or zone and zone.name == &"Balcony":
		($Play/Lookout as Checkpoint).activate()
	await get_tree().create_timer(8.0, false).timeout
	Music.set_state(&"calm")

## What moves or shows both waits until both are there, on their feet; whoever is there first is told. False when it is no use any more,
## or somebody waits for the same thing already.
func _both_at(what: StringName, here: Callable) -> bool:
	if not Coop.active:
		return true
	if _gathering.has(what):
		return false
	_gathering[what] = true
	var asked := false
	while _empty(what) or not here.call() or not Coop.all_up() and Coop.together():
		if _empty(what):                         # nobody stands there any more: whoever comes next asks again
			_gathering.erase(what)
			return false
		if not asked and Coop.together() and Coop.all_up():
			asked = true
			for p in Coop.players():
				if _waits_for(what, p):
					Coop.tale.ask_to_wait(p)
					break
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return false
	_gathering.erase(what)
	return true

func _empty(what: StringName) -> bool:
	match what:
		&"ring":
			return not ($Play/RingWatch as TriggerVolume).has_player()
		&"wound":
			return not ($Play/WoundWatch as TriggerVolume).has_player()
	return not ($Play/Balcony as Zone).has_player()

func _waits_for(what: StringName, p: Player) -> bool:
	match what:
		&"ring":
			return p in ($Play/RingWatch as TriggerVolume).get_overlapping_bodies()
		&"wound":
			return p in ($Play/WoundWatch as TriggerVolume).get_overlapping_bodies()
	return p in ($Play/Balcony as Zone).get_overlapping_bodies()

func _all_in(place: TriggerVolume) -> Callable:
	return func() -> bool: return not Coop.together() or place.holds_all()

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	if id in [&"l5_seen", &"l5_answered"]:
		_lay_ways()
	if Coop.guest:
		if id == &"l5_brood_dead":
			EngineStill.let_go(find_child("Trunk", true, false))
			heart.bare_wound()
			Music.set_state(&"silence")
	if id in [&"l5_feed_1", &"l5_feed_2", &"l5_feed_3"]:
		var n := heart.feeds_shut()
		heart.ease_pace()
		Game.set_objective(LEFT[n])
		# The places one passes between the feeds save again
		for id_: String in ["ControlSafe", "NorthLedge", "RingEdge"]:
			(get_node("Play/" + id_) as Checkpoint).used = false
		if n == 1:
			Story.direct(&"d5_slow")
		else:
			Story.cancel(&"d5_slow")
		# Coming up from the auricle, the shelf is empty: this is the quiet stretch
		var shelf: EncounterZone = $Play/FightShelf
		if id == &"l5_feed_2" and not shelf.running and not shelf.done:
			shelf.monitoring = false
			shelf.done = true
		if n == 3:
			bore.still()
			Story.direct(&"d5_sacs")
	elif id == &"l5_answered":
		ending.prepare()          # a second player hears of the way out by this alone
	elif id == &"l5_control" and heart.feeds_shut() < 3:
		Game.set_objective(LEFT[heart.feeds_shut()])

## The thump covers small noises, for as long as it lasts.
func _on_beat(_strength: float) -> void:
	Game.hearing_scale = 0.25
	await get_tree().create_timer(1.5, false).timeout
	Game.hearing_scale = 1.0

# ---- allies ----------------------------------------------------------------

func _call_allies(prefix: String, where: Node) -> void:
	if Coop.guest:
		return                                   # the host's come over by themselves
	for mark: Node3D in where.find_children(prefix + "*", "Marker3D", true, false):
		# Who has fallen does not stand there again
		var lost := StringName("l5_lost_" + String(mark.name))
		if Game.flag(lost):
			continue
		var e: Enemy = (load("res://enemies/warden.tscn") as PackedScene).instantiate()
		$Play.add_child(e)
		e.global_transform = mark.global_transform
		e.reset_physics_interpolation()
		_allies.append(e)
		e.died.connect(func(_e: Enemy) -> void: Game.set_flag(lost))

func _living() -> int:
	return _allies.filter(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Enemy).alive).size()

# ---- the Brood Mother --------------------------------------------------------

func _find_brood() -> void:
	for child in fight.get_children():
		if child is Brood:
			brood = child
	if not brood or fight.done:
		return
	if Game.flag(&"l5_brood_dead"):           # saved on the deck before the last of her young had dropped
		fight.load_state(true)
		return
	($Play/Perches as EnginePerches).follow(brood)
	brood.process_mode = Node.PROCESS_MODE_DISABLED
	brood.phase_changed.connect(_on_phase)
	brood.died.connect(func(_e: Enemy) -> void: _brood_dead())
	_sleep(true)

## In her shell nothing can hurt her or notice her, so a shot from the gallery cannot start the fight early.
func _sleep(on: bool) -> void:
	for group: StringName in [&"enemy", &"combatant", &"boss"]:
		if on:
			brood.remove_from_group(group)
		else:
			brood.add_to_group(group)
	for box: CollisionObject3D in brood.model.hitboxes:
		if on:
			box.set_meta(&"layer", box.collision_layer)
			box.collision_layer = 0
		else:
			box.collision_layer = box.get_meta(&"layer", Layers.HITBOX)

## The guest's copy of her is let out of her sleep when the host's fight begins.
func _brood_seen_awake() -> void:
	if Coop.guest and is_instance_valid(brood) and brood.process_mode == Node.PROCESS_MODE_DISABLED:
		brood.process_mode = Node.PROCESS_MODE_INHERIT
		_sleep(false)
		# Somebody who came late has not seen her case give way
		await get_tree().create_timer(3.0, false).timeout
		if is_inside_tree():
			(find_child("Shell", true, false) as Node3D).hide()

func _wake_brood() -> void:
	var no := func() -> bool: return heart.feeds_shut() < 3 or Game.flag(&"l5_brood_dead") or fight.running or not is_instance_valid(brood)
	if no.call() or not await _both_at(&"ring", _all_in($Play/RingWatch)) or no.call():
		return
	Story.cancel(&"d5_sacs")
	# Whichever way the feeds were shut, a death to her costs only her
	var edge: Checkpoint = $Play/RingEdge
	edge.restore_health = 100.0
	edge.activate()
	_nobody_left(false)
	await Story.cutscene(&"l5_wake")
	Game.set_objective("Kill the Brood Mother")
	brood.process_mode = Node.PROCESS_MODE_INHERIT
	_sleep(false)
	fight.start()
	bags = EngineBags.new()
	add_child(bags)
	bags.begin(fight, player)

func _crack_shell() -> void:
	var shell := find_child("Shell", true, false) as MeshInstance3D
	# The scene has split it already, unless it was skipped before that
	var m := shell.material_override as ShaderMaterial
	if not m:
		m = (load("res://levels/l5_engine/materials/infection.tres") as ShaderMaterial).duplicate()
		shell.material_override = m
	EngineStill.let_go(shell)
	var at := (brood.global_position if is_instance_valid(brood) else shell.global_position) + Vector3.UP * 2.0
	Sfx.play(&"sac_burst", at, 4.0, 0.7)
	for i in 14:
		Fx.burst(&"blood", at + Vector3(randf_range(-2, 2), randf_range(-1, 2.5), randf_range(-2, 2)), Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)), 1.6)
	Fx.shake(0.7, at, 60.0)
	var t := create_tween()
	# Below 0.3 nothing shows yet, and by 0.75 there is little left
	t.tween_method(func(v: float) -> void: m.set_shader_parameter(&"gone", v), 0.3, 0.75, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_method(func(v: float) -> void: m.set_shader_parameter(&"gone", v), 0.75, 1.1, 0.4)
	t.tween_callback(shell.hide)

func _on_phase(phase: int) -> void:
	($Play/Perches as EnginePerches).phase(phase)
	bags.phase(phase)
	if phase == 2:
		Game.set_objective("Climb after the Brood Mother")
		if Game.flag(&"warden_truce"):
			_call_allies("RingAlly", $Play)
	elif phase == 3:
		Game.set_objective("Get up to the drill deck")

func _brood_dead() -> void:
	for e: Node in fight.get_children():
		if e is Enemy and (e as Enemy).alive and e != brood:
			(e as Enemy).take_hit(Hit.make(9999.0, &"blast", null, (e as Enemy).global_position, Vector3.UP, 2.0))
	# Counted now: after a reload from here on they are not all there
	Game.set_flag(&"l5_wardens", _living())
	Game.set_flag(&"l5_brood_dead")
	EngineStill.let_go(find_child("Trunk", true, false))
	heart.bare_wound()
	Music.set_state(&"silence")
	Game.set_objective("Go to the wound")
	# It may have died with the player already standing there
	if ($Play/WoundWatch as TriggerVolume).has_player():
		_at_the_wound()

# ---- the bore, the silence, the rhythm -----------------------------------------

func _at_the_wound() -> void:
	if not Game.flag(&"l5_brood_dead") or Game.flag(&"l5_told") or Game.flag(&"l5_pulled") or _quiet > 0.0:
		return
	if not await _both_at(&"wound", _all_in($Play/WoundWatch)) or _quiet > 0.0:
		return
	_quiet = 0.1
	Music.set_state(&"silence")
	# Down to "Pull it."; the scene tells its two halves apart by l5_pulled
	await Story.cutscene(&"cs_bore")
	Game.set_flag(&"l5_told")
	_may_pull()

func _may_pull() -> void:
	if pair_pull:
		pair_pull.wanted = true
	else:
		pull.enabled = true
	_ask_to_pull()

func _ask_to_pull() -> void:
	Game.set_objective("Take turns to pull the bore out" if Coop.together() else "Pull the bore")

func _pulled() -> void:
	Game.set_flag(&"l5_pulled")
	Game.set_objective("")
	if pair_pull:
		pair_pull.wanted = false
	_say(&"pulled")
	# One more beat, a poor one. Then none, and Tully counts from it.
	await get_tree().create_timer(3.2, false).timeout
	_say(&"last_beat")
	await get_tree().create_timer(0.9, false).timeout
	_say(&"still")
	_all_fall()
	if Coop.together() and not await Coop.until_up():
		return
	await Story.cutscene(&"cs_bore")
	# What a host let out as it fell
	_all_fall()
	_collar()

func _collar() -> void:
	_say(&"rhythm")
	_ask_to_strike(0)

# ---- both machines -------------------------------------------------------------

func _say(what: StringName, value: Variant = null) -> void:
	_stage = what
	Coop.tell(self, what, value)

func coop_told(what: StringName, value: Variant) -> void:
	match what:
		&"pulled":
			_show_pulled()
		&"last_beat":
			WorldFx.current.beating = true
			WorldFx.current.strength = 0.35
			WorldFx.current.knock(0.35)
		&"still":
			heart.stop()
			_hush(true)
			bore.still()
		&"rhythm":
			rhythm.begin()
		&"words":
			words.begin()
		&"answered":
			_show_answer()
		&"run":
			if value is float:
				_run(value)
		&"out":
			_show_out()
		&"up":
			_risen = _risen or value == Coop.number(player)
		&"aboard":
			if Coop.guest:
				if value is Array and value.size() == 4 and value.all(func(v: Variant) -> bool: return v is int):
					_figures = value
				_leaving = true
				player.set_control(false)
				hud.visible = false
		&"late":
			if Coop.guest and value is Array and value.size() == 4 and value[0] is StringName and value[1] is int and value[2] is float and value[3] is Array:
				_catch_up(value[0], value[1], value[2], value[3])

## Host: whoever is let in now has seen nothing of it.
func _tell_newcomer() -> void:
	if Coop.host and Coop.together() and _stage:
		Coop.world.tell(self, &"late", [_stage, rhythm.count, rhythm.clock, words.now()], false)

func _catch_up(stage: StringName, strokes: int, at_clock: float, said: Array) -> void:
	if stage in [&"pulled", &"last_beat", &"still", &"rhythm", &"words"]:
		bore.gone()
	if stage in [&"still", &"rhythm", &"words"]:
		heart.stop()
		_hush(true)
	if stage == &"rhythm" and strokes < EngineRhythm.STROKES:
		rhythm.begin(clampi(strokes, 0, EngineRhythm.STROKES), maxf(at_clock, 0.0))
	elif stage == &"words":
		words.carry_on(said)

func _show_pulled() -> void:
	bore.fly()
	WorldFx.current.beating = false
	Settings.rumble(1.0, 1.0, 0.8)
	player.motor.push(EngineBoreAxis.UP * Vector3(9, 0, 9) + Vector3.UP * 2.0)
	if Coop.guest:
		return                                   # the noise and the sparks come over from the host
	var at := pull.global_position
	Sfx.play(&"pipe_burst", at, 6.0, 0.7)
	Sfx.play(&"sac_burst", at, 6.0, 0.55)
	Fx.flash(at, Color("ff7a40"), 14.0, 24.0, 1.6)
	Fx.shake(1.0)
	for i in 10:
		Fx.burst(&"blood", at, EngineBoreAxis.UP + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.3), randf_range(-0.4, 0.4)), 2.2)

## Everything that makes a noise by itself stops. Only the player is left.
func _hush(on: bool) -> void:
	Music.set_state(&"silence" if on else &"calm")
	Music.set_ambience(&"" if on else &"amb_heart")
	for sound: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D", true, false):
		if on and sound.playing and sound.stream and sound.stream.get_length() > 8.0:
			create_tween().tween_property(sound, "volume_db", -70.0, 3.0)
	for fx: GPUParticles3D in find_children("*", "GPUParticles3D", true, false):
		fx.speed_scale = 0.12 if on else 1.0
	WorldFx.current.strength = 0.9

func _on_stroke(count: int) -> void:
	heart.stir(0.10 * count)
	if count < EngineRhythm.STROKES:
		_ask_to_strike(count)

func _ask_to_strike(count: int) -> void:
	var how := "Strike again when all nine lamps are lit" if count else "Strike the collar three times, nine seconds apart"
	if rhythm.in_two():
		how = "Strike together when all nine lamps are lit" if count == EngineRhythm.STROKES - 1 else \
				"If you did not strike first, strike when all nine lamps are lit" if count else "Strike the collar in turn, nine seconds apart"
	Game.set_objective(how)

## Three strokes, nine seconds apart, and still nothing. But nobody has said hello.
func _kept() -> void:
	Game.set_objective("")
	await get_tree().create_timer(9.0, false).timeout
	Game.set_flag(&"l5_kept")
	_chimes()

func _chimes() -> void:
	_say(&"words")
	_ask_to_play()

func _ask_to_play() -> void:
	Game.set_objective("Play the words on the chimes, taking turns after each note" if words.in_two() else "Play the words on the chimes")

## Host: somebody has left or come in, and what is asked of two is not what is asked of one. How far they are stays as it is.
func _ask_again() -> void:
	if Coop.guest:
		return
	if pair_pull and pair_pull.wanted:
		_ask_to_pull()
	elif _stage == &"rhythm" and rhythm.active:
		_ask_to_strike(rhythm.count)
	elif _stage == &"words" and words.at >= 0 and not Game.flag(&"l5_last_word"):
		_ask_to_play()

## After GO there is no way back: until then they may look about as long as they like, and it is saved.
func _on_word(which: int) -> void:
	if Coop.guest or which < EngineWords.ORDER.size() - 1 or Game.flag(&"l5_last_word"):
		return
	Game.set_flag(&"l5_last_word")
	Game.set_objective(LAST_WORD)
	keep_progress($Play/DrillDeck)

## She has heard GO, and said it back. One more bar of nothing. Then her own beat.
func _said_go() -> void:
	Game.set_objective("")
	await get_tree().create_timer(9.0, false).timeout
	if not await Coop.until_up():
		return
	Game.set_flag(&"l5_answered")
	# Nobody should have to say it all twice
	($Play/DrillDeck as Checkpoint).activate()
	_say(&"answered")
	await get_tree().create_timer(5.5, false).timeout
	_nobody_left()
	_say(&"run", 0.0)

func _show_answer() -> void:
	EngineSound.play("answer", self, null, 2.0)
	heart.answer()
	_hush(false)
	Settings.rumble(0.8, 1.0, 1.2)
	if not Coop.guest:
		Fx.flash(pull.global_position, Color("ffb090"), 20.0, 40.0, 2.5)
		Fx.shake(0.9)

# ---- the way out ----------------------------------------------------------------

func _run(at_clock: float) -> void:
	Game.set_objective("Get out. Go up")
	Music.set_theme(&"engine")
	Music.set_state(&"combat")
	EngineSound.play("inhale", self, null, 0.0)
	escape.begin(player, at_clock)
	ending.prepare()
	for fx in find_children("Breath*", "GPUParticles3D", true, false):
		(fx as GPUParticles3D).emitting = true

## Her heart stands still, and all that lives by it drops: a fight left unfinished elsewhere is not carried into the silence.
func _all_fall() -> void:
	for zone: EncounterZone in find_children("*", "EncounterZone", true, false):
		zone.monitoring = false
		zone.done = true
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.hostile_to_player():
			e.take_hit(Hit.make(9999.0, &"blast", null, e.global_position, Vector3.UP, 1.0))

## Whatever still hides in the corners has other things to think about now. With her awake, only fights already begun go on.
func _nobody_left(at_all := true) -> void:
	for zone: EncounterZone in find_children("*", "EncounterZone", true, false):
		if not at_all and (zone.running or zone == fight):
			continue
		zone.monitoring = false
		zone.done = true
		for e in zone.get_children():
			if e is Enemy:
				e.queue_free()

## Whoever is up first waits for the other: the sea still comes behind them, and a hand down there may still be needed.
func _last_draught(who: Player) -> void:
	if Coop.guest or Game.flag(&"l5_out"):
		return
	var n := Coop.number(who)
	if n not in _up:
		_up.append(n)
	Coop.tell(self, &"up", n)
	if _waiting_up:
		return
	_waiting_up = true
	var told := false
	# Once somebody waits, it is over only for those who are really up there: if the other leaves the game meanwhile, whoever is
	# left below still has the way before them. Alone from the start, it is over in the last draught.
	var alone := not Coop.together()
	while not alone and not Coop.players().all(func(p: Player) -> bool: return Coop.number(p) in _up and p.global_position.y > SEA - 8.0):
		if not told and Coop.together() and Coop.all_up():
			told = true
			Coop.tale.ask_to_wait(who)
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	_waiting_up = false
	Game.set_flag(&"l5_out")
	_say(&"out")

func _show_out() -> void:
	EngineSound.play("blow", self, null, 2.0)
	_open_air()
	await get_tree().create_timer(5.0, false).timeout
	escape.stop()
	_ashore()

## Out under the sky, with nothing left to run from.
func _open_air() -> void:
	Music.set_theme(&"ending")
	Music.set_state(&"calm")
	for p: AudioStreamPlayer in Music._players.values():
		p.seek(49.0)

func _ashore() -> void:
	WorldFx.current.strength = 0.15
	Game.set_objective("Take the rope down to the Nellie")

## Over the cliff: the sea is kind this evening and puts them back by the rope.
func _physics_process(_delta: float) -> void:
	var at := player.global_position
	# Inside the blowhole the wind sees to it
	var inside := Vector2(at.x + 66.0, at.z + 174.0).length() < 22.0
	if inside and at.y < SEA - 8.0:
		_risen = false                           # down again, to the other one
	if _leaving or at.y > SEA + 1.0 or not (_risen or Game.flag(&"l5_out")) or not player.alive or inside:
		return
	Sfx.play(&"splash", player.global_position, 2.0)
	player.velocity = Vector3.ZERO
	player.global_position = ($Play/RopeUse as Node3D).global_position + Vector3(4.0, 0.8, 0.0)
	player.reset_physics_interpolation()

func _aboard() -> void:
	if _leaving:
		return
	_leaving = true
	Game.set_flag(&"wardens_saved", int(Game.flag(&"wardens_saved")) + int(Game.flags.get("l5_wardens", _living())))
	# Now, before either of them reads it: a guest's machine does not count what is killed
	_figures = EngineTally.count()
	_say(&"aboard", _figures)
	player.set_control(false)
	await ending.prepare()
	hud.visible = false
	await Story.cutscene(&"cs_ending")
	_last_picture()

## The camera stays on the empty sea while the numbers go by.
func _last_picture() -> void:
	player.set_control(false)
	var cam := Camera3D.new()
	add_child(cam)
	var shot := find_child("LastShot", true, false) as Node3D
	cam.global_transform = shot.global_transform
	cam.fov = 50.0
	cam.make_current()
	ending.hide()
	var tally := EngineTally.new()
	tally.figures = _figures
	add_child(tally)
	await tally.finished
	hud.visible = true
	finish()
