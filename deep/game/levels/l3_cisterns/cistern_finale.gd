class_name CisternFinale extends Node3D
# The last stand at the black lake. A few things come to kill you; far more only want to get past. Then nothing.
# With two, the host runs the stand and says when it is over; each machine then shows its own player the rest.
# Children: In* markers where they enter, Out markers they run for (in order), and the EncounterZone "Stand".

const LENGTH := 64.0
const MOST := 13
## Seconds of her one slow blink.
const BLINK := 7.4

@export var eye: CisternEye
@export var stand: EncounterZone

var running := false
var time := 0.0
var _runners: Array[Enemy] = []
var _bumped := {}
var _next := 0.0
var _way: Node3D
var _doors: Array[Node3D] = []
var _rumble: AudioStreamPlayer3D
var _player: Player
var _ended := false
var _lids: Tween
## Host: the last thing said of it and when, for somebody who comes in the middle.
var _said := &""
var _said_at := 0.0

func _ready() -> void:
	_way = get_node("Way")
	for child in get_children():
		if child.name.begins_with("In"):
			_doors.append(child)
	Coop.tale.readied.connect(_tell_newcomer)

## `at`: how far it has gone already, for somebody who comes late.
func begin(player: Player, at := 0.0) -> void:
	if running or _ended:
		return
	running = true
	time = at
	_player = player
	Music.set_state(&"silence")
	_rumble = CisternSound.loop("stampede", self, -40.0, 16.0, &"Sfx")
	if _rumble:
		_rumble.position = to_local(Vector3(0, 27, 122))
	await get_tree().create_timer(maxf(4.0 - at, 0.0), false).timeout
	if not is_inside_tree() or _ended:
		return
	if time < LENGTH:
		Music.set_state(&"combat")
	Game.set_objective("Stay alive")
	stand.start()

func _physics_process(delta: float) -> void:
	if not running:
		return
	time += delta
	if _rumble:
		var swell := smoothstep(0.0, 14.0, time) * (1.0 - smoothstep(LENGTH - 3.0, LENGTH + 5.0, time))
		_rumble.volume_db = linear_to_db(maxf(swell, 0.001)) + 3.0
	if Coop.guest:
		return
	if Coop.active and fmod(time, 1.0) < delta:
		Coop.tell(self, &"at", time, true)
	if _player and time > 6.0 and time < LENGTH and fmod(time, 1.6) < delta:
		Fx.shake(0.05 + 0.10 * smoothstep(10.0, 50.0, time), _player.global_position, 30.0)
	_next -= delta
	if time < LENGTH and time > 7.0 and _next <= 0.0 and _runners.size() < MOST:
		_next = lerpf(2.6, 0.8, smoothstep(8.0, 50.0, time)) * randf_range(0.7, 1.3)
		_send()
	# One that is gone cannot be erased from an array of enemies; the others can be kept
	_runners.assign(_runners.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive))
	for e in _runners.duplicate():
		_herd(e)
	if time >= LENGTH and not _ended:
		_ended = true
		_stop()

func _send() -> void:
	var kind := &"skitter"
	var roll := randf()
	if time > 18.0 and roll < 0.30:
		kind = &"host"
	elif time > 38.0 and roll < 0.42:
		kind = &"stalker"
	elif time > 50.0 and roll < 0.52:
		kind = &"warden"
	var e: Enemy = (load("res://enemies/%s.tscn" % kind) as PackedScene).instantiate()
	add_child(e)
	var from: Node3D = _doors.pick_random()
	e.global_position = from.global_position + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8))
	e.rotation.y = from.global_rotation.y
	e.reset_physics_interpolation()
	flee(e)

## Fear of something behind it. Whatever it was doing, it now only runs.
func flee(e: Enemy) -> void:
	e.senses.sight = 0.0
	e.senses.hearing = 0.0
	e.senses.feel = 0.0
	e.senses.memory = 0.0
	e.dormant = false
	_calm(e)
	e.walk_speed = e.run_speed * 0.92
	e.acceleration = 30.0
	e.patrol = _way
	if e not in _runners:
		_runners.append(e)

func _calm(e: Enemy) -> void:
	e.senses.target = null
	e.senses.awareness = 0.0
	e._set_fighting(false)
	e._to(Enemy.State.IDLE)

func _herd(e: Enemy) -> void:
	e._search_wait = 0.0
	# Shot at, they stumble, and run on. They never turn on you.
	if e.is_hunting() and e.state != Enemy.State.STAGGER or e.state == Enemy.State.SEARCH:
		_calm(e)
	var gap := INF
	for p in Coop.players():
		var far := e.global_position.distance_to(p.global_position)
		gap = minf(gap, far)
		if far < e.body_radius + 0.75 and e.velocity.length() > 2.0 and time - float(_bumped.get([e, p], -9.0)) > 1.6 and p.alive:
			_bumped[[e, p]] = time
			var way := (p.global_position - e.global_position).normalized()
			p.take_hit(Hit.make(5.0 + 3.0 * e.mass, &"melee", null, p.aim_point(), way, 5.0 + 2.0 * e.mass))
	if e.global_position.z < 64.0 and (gap > 12.0 or not Coop.watchers(get_viewport().get_camera_3d()).any(func(eyes: Camera3D) -> bool: return EncounterZone._seen(eyes, e.global_position))):
		_runners.erase(e)
		e.queue_free()

func _stop() -> void:
	# Even the ones that were killing you stop, and go.
	stand.done = true
	stand.running = false
	for child in stand.get_children():
		if child is Enemy and (child as Enemy).alive:
			flee(child)
	Coop.tell(self, &"over")
	var limit := 9.0
	while _runners.size() > 0 and limit > 0.0 and is_inside_tree():
		await get_tree().create_timer(0.5, false).timeout
		limit -= 0.5
	for e in _runners:
		if is_instance_valid(e):
			e.queue_free()
	_runners.clear()
	Coop.tell(self, &"still")
	if not await Coop.until_up():
		return
	Coop.tell(self, &"smooth")
	await get_tree().create_timer(5.5, false).timeout
	if await Coop.until_up():
		reveal()

func reveal() -> void:
	running = false
	_ended = true
	# Whatever still hunts far off would keep her name off the screen
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if e.alive and e.is_hunting():
			_calm(e)
	Coop.tell(self, &"slow")
	Game.set_objective("")
	await Story.cutscene(&"cs_eye")
	Game.set_flag(&"revealed")
	Coop.tell(self, &"awake")

## Host: whoever is let in now has heard nothing of what was said before.
func _tell_newcomer() -> void:
	if Coop.host and Coop.together() and (running or _said):
		Coop.world.tell(self, &"late", [time, _said, _said_at], false)

## Guest: how far it is, and what has been said of it last. A scene that is on is shown by CoopTale.
func _catch_up(at: float, said: StringName, since: float) -> void:
	var me := (Game.level as Level).player
	if not said:
		begin(me, at)
		return
	time = at
	_ended = true
	if said != &"over":
		_hush()
	if said in [&"smooth", &"slow", &"awake"]:
		eye.lake.set_shader_parameter("ripple", 0.012)
	if said in [&"slow", &"awake"]:
		WorldFx.current.interval = 9.0
	if said == &"awake":
		settle()
		_awake(since)
	else:
		Music.set_state(&"silence")

## What the host says of it, and alone what follows from one to the next.
func coop_told(what: StringName, value: Variant) -> void:
	if what not in [&"at", &"late"]:
		_said = what
		_said_at = Coop.clock()
	match what:
		&"late":
			if Coop.guest and value is Array and value.size() == 3 and value[0] is float and value[1] is StringName and value[2] is float:
				_catch_up(value[0], value[1], maxf(Coop.clock() - value[2], 0.0))
		&"at":
			# Somebody who joined in the middle of it
			if value is float and absf(time - value) > 0.5:
				time = value
		&"over":
			_ended = true
			Music.set_state(&"silence")
		&"still":
			_hush()
		&"smooth":
			create_tween().tween_method(func(v: float) -> void: eye.lake.set_shader_parameter("ripple", v), 0.10, 0.012, 4.0)
		&"slow":
			running = false
			_ended = true
			_hush()
			WorldFx.current.interval = 9.0
		&"awake":
			_awake()

func _hush() -> void:
	if _rumble:
		_rumble.queue_free()
		_rumble = null

## `late`: seconds of it that somebody who has just come has missed.
func _awake(late := 0.0) -> void:
	if not _player:
		_player = (Game.level as Level).player
	var level := Game.level as Level
	eye.target = _player
	# One slow blink, and the name stands in the dark of it
	var blink := create_tween()
	blink.tween_interval(0.8)
	blink.tween_property(eye, "open", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	blink.parallel().tween_property(eye, "wake", 0.3, 0.9)
	blink.tween_callback(level.hud.show_title.bind("LEVIATHAN"))
	blink.tween_interval(4.0)
	blink.tween_property(eye, "open", 1.0, 1.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	blink.parallel().tween_property(eye, "wake", 1.0, 1.5)
	if late > 0.0:
		# The name is still shown, however late
		blink.custom_step(minf(late, BLINK - 0.05))
	await blink.finished
	await get_tree().create_timer(maxf(1.6 - maxf(late - BLINK, 0.0), 0.0), false).timeout
	await _exhale(maxf(late - BLINK - 1.6, 0.0))
	level.finish()

## The breath that throws Marlow up and out of her, and into the next level.
func _exhale(late := 0.0) -> void:
	WorldFx.current.interval = 9.0
	CisternSound.once("breath_out", eye, 8.0, 40.0)
	var air := CisternExhale.new()
	add_child(air)
	air.setup(_player)
	air.time = minf(late, CisternExhale.LENGTH)
	var tween := create_tween()
	tween.tween_property(eye, "pupil", 0.8, 1.6).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_method(func(v: float) -> void: eye.lake.set_shader_parameter("ripple", v), 0.012, 0.004, 1.6)
	tween.tween_property(eye, "open", 0.62, 4.0).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_method(func(v: float) -> void: eye.lake.set_shader_parameter("ripple", v), 0.02, 0.35, 5.0)
	_player.invulnerable = true
	await get_tree().create_timer(maxf(CisternExhale.LENGTH - late, 0.0), false).timeout

## Called by the cutscene as it starts. Nine seconds pass before anyone speaks.
func open_eye() -> void:
	eye.target = get_node("Watch")
	eye.pupil = 1.0
	CisternSound.once("lid", eye, 6.0, 30.0)
	_lids = eye.create_tween()
	var tween := _lids
	tween.tween_property(eye, "wake", 0.35, 1.4)
	tween.parallel().tween_property(eye, "open", 0.07, 1.6).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.7)
	tween.tween_property(eye, "open", 1.0, 4.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(eye, "wake", 1.0, 5.2)
	tween.tween_property(eye, "pupil", 0.22, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## The scene was skipped, or is over: leave her as she ended.
func settle() -> void:
	if _lids:
		_lids.kill()
	eye.open = 1.0
	eye.wake = 1.0
	eye.pupil = 0.35
