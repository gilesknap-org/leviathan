class_name EncounterZone extends TriggerVolume
# A fight. Marker3D or SpawnPoint children are entrances; Enemy children are residents, already
# there. Waves are text: "skitter*3, host". Complete when everything is dead.

signal started
signal wave_started(index: int)
signal completed

enum Trigger { ON_ENTER, ON_FLAG, MANUAL }

@export var waves: PackedStringArray = PackedStringArray()
@export var trigger := Trigger.ON_ENTER
@export var start_flag := &""
## The next wave comes when this many are left alive...
@export var next_when_left := 1
## ...after this many seconds.
@export var wave_delay := 2.5
## Seconds between arrivals within a wave.
@export var arrival_gap := 0.7
## Doors shut and locked until the fight is over.
@export var lock_doors: Array[Door] = []
## Closest an entrance may be to the player.
@export var min_distance := 7.0
## Residents attack as soon as the zone is entered.
@export var wake_residents := false
## New arrivals know where the player is.
@export var hunting := true
@export var flag_on_complete := &""
@export var direct_on_complete := &""
@export var objective_on_complete := ""

var running := false
var done := false
var wave := -1

var _alive: Array[Enemy] = []
## Whoever was alive when the fight was broken off.
var _survivors: Array = []
var _arrival := 0
var _pending := 0
var _waiting := false
var _last_spawn: Node3D
var _boss := false
# Enemy -> [seconds out of everybody's sight without making way, times brought back, metres it had left to walk, to where]
var _astray := {}

## Out of sight for this long while something waits for the end of the fight, they come in again by an entrance.
const ASTRAY := 25.0
## Unless they are on a longer way than this and getting along it.
const LONG_WAY := 12.0

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"encounter")
	for child in get_children():
		if child is Enemy:
			_adopt(child)
			_boss = _boss or child is Boss
	Game.flag_changed.connect(_on_flag)
	if Game.level is Level and Game.level.peace:
		load_state(true)
		_quiet()

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	# A fight begun by a flag or a script has nothing left to start it again after a reload.
	# A boss has: its level wakes it, and takes a fight already running for one it has begun.
	if _survivors.any(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive):
		return {left = _survivors.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive).map(func(e: Enemy) -> Array:
			var at := e.global_position
			return [String(e.id), at.x, at.y, at.z, e.global_rotation.y, e.model.look_name()])}
	var alone := trigger == Trigger.ON_FLAG or trigger == Trigger.MANUAL and not _boss
	return true if done else ("running" if running and alone else null)

func load_state(value: Variant) -> void:
	if value is String:
		start.call_deferred()
		return
	done = true
	for e in _alive:
		e.queue_free()
	_alive.clear()
	if value is Dictionary:
		_quiet()
		for one: Array in value.left:
			var e: Enemy = (load("res://enemies/%s.tscn" % one[0]) as PackedScene).instantiate()
			e.model.look = EnemyModel.Looks.named(e.id, str(one[5])) if one.size() > 5 else -1
			add_child(e)
			e.global_position = Vector3(one[1], one[2], one[3])
			e.rotation.y = one[4]
			_survivors.append(e)

## Somebody may be waiting for the end of a fight that does not come any more.
func _quiet() -> void:
	if flag_on_complete:
		Game.set_flag.call_deferred(flag_on_complete)

## Left behind in the middle of it.
func break_off() -> void:
	if running:
		running = false
		done = true
		_survivors.append_array(_alive)
		_alive.clear()

func _on_flag(id: StringName, value: Variant) -> void:
	if trigger == Trigger.ON_FLAG and id == start_flag and value:
		start()

func _entered(_player: Player) -> void:
	if trigger == Trigger.ON_ENTER:
		start()
	if running:
		_lock(true)

func start() -> void:
	if running or done or Coop.guest:
		return
	running = true
	# A resident may notice the player from outside; the doors then wait until they come in.
	if has_player() or trigger != Trigger.ON_ENTER:
		_lock(true)
	if wake_residents:
		for e in _alive:
			_point_at_player(e, randf_range(0.0, 0.8))
	started.emit()
	_mind_the_astray()
	if waves:
		_next_wave(0.3)
	else:
		_check()

func _lock(on: bool) -> void:
	for door in lock_doors:
		if door and door.sealed != on:
			door.seal(on)

func remaining() -> int:
	return _alive.size() + _pending

func _adopt(e: Enemy) -> void:
	_alive.append(e)
	e.died.connect(_on_died)
	e.alerted.connect(func(_who: Enemy) -> void: start())
	if e.has_signal(&"released"):
		e.connect(&"released", _on_released)
	if e is Boss:
		(e as Boss).wants_help.connect(_on_help)
	e.tree_exited.connect(_on_gone.bind(e))

## A boss calling for more.
func _on_help(id: StringName, count: int) -> void:
	_pending += count
	for i in count:
		await _bring(id)
		_pending -= 1

func _on_released(young: Enemy) -> void:
	if done:
		return
	_adopt(young)

func _on_died(e: Enemy) -> void:
	_alive.erase(e)
	# A host may still let something out; wait to be sure.
	if e.has_signal(&"released"):
		_pending += 1
		await get_tree().create_timer(1.3, false).timeout
		_pending -= 1
	_check()

func _on_gone(e: Enemy) -> void:
	if e in _alive and is_inside_tree():
		_alive.erase(e)
		_check()

func _check() -> void:
	if done or not running or _waiting or not is_inside_tree() or Coop.guest:
		return
	if wave + 1 < waves.size():
		if remaining() <= next_when_left:
			_next_wave(wave_delay)
	elif remaining() == 0:
		_complete()

func _next_wave(delay: float) -> void:
	_waiting = true
	await get_tree().create_timer(delay, false).timeout
	_waiting = false
	# A level may end a fight early; nobody else comes then.
	if done:
		return
	wave += 1
	wave_started.emit(wave)
	var ids := Coop.wave(parse(waves[wave]), self)
	_pending += ids.size()
	var positions := {}
	var number := wave + 1
	for id in ids:
		if not is_inside_tree() or done:
			return
		positions[id] = positions.get(id, 0) + 1
		await _bring(id, "%s/wave/%d/%d" % [save_key(), number, positions[id]])
		_pending -= 1
		await get_tree().create_timer(arrival_gap * randf_range(0.6, 1.3), false).timeout
	_check()

## "skitter*3, host" -> [skitter, skitter, skitter, host]
static func parse(text: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for item in text.split(",", false):
		var bits := item.strip_edges().split("*")
		for i in maxi(1, int(bits[1]) if bits.size() > 1 else 1):
			out.append(StringName(bits[0].strip_edges()))
	return out

func _bring(id: StringName, key := "") -> void:
	var path := "res://enemies/%s.tscn" % id
	if not ResourceLoader.exists(path):
		push_warning("%s: no enemy '%s'" % [name, id])
		return
	var spot := _entrance(id)
	var cue: StringName = spot.cue if spot is SpawnPoint else &"spawn_scrape"
	Sfx.play(cue, spot.global_position, 3.0)
	await get_tree().create_timer(0.55, false).timeout
	if not is_inside_tree() or done:
		return
	var e: Enemy = (load(path) as PackedScene).instantiate()
	_arrival += 1
	e.model.spawn_key = key if key else "%s/extra/%s/%d" % [save_key(), id, _arrival]
	add_child(e)
	var off := Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4))
	if spot is SpawnPoint and spot.on_surface:
		off = Vector3.ZERO
	elif not _grounded(spot, off):
		off = Vector3.UP * 0.05
	e.global_position = spot.global_position + off
	e.rotation = Vector3(0, spot.global_rotation.y, 0)
	if spot is SpawnPoint and spot.on_surface and e.has_method(&"mount"):
		e.call(&"mount", spot.global_position, spot.global_basis.y.normalized())
	e.reset_physics_interpolation()
	_adopt(e)
	e.arrive()
	if hunting:
		_point_at_player(e, 0.25)

## Rock is only solid from outside: whoever comes in inside it falls out of the world.
static func _grounded(spot: Node3D, off := Vector3.ZERO) -> bool:
	if spot is SpawnPoint and (spot as SpawnPoint).on_surface:
		return true
	var from := spot.global_position + off + Vector3.UP * 0.3
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 14.0, Layers.WORLD)
	return not spot.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _point_at_player(e: Enemy, delay: float) -> void:
	var near: Player
	for p in Coop.players():
		if p.alive and (not near or e.global_position.distance_to(p.global_position) < e.global_position.distance_to(near.global_position)):
			near = p
	if near:
		e.told(near.global_position, delay)

func _entrance(id: StringName) -> Node3D:
	var options: Array[Node3D] = []
	for child in find_children("*", "Marker3D", true, false):
		if not child is SpawnPoint or (child as SpawnPoint).allows(id):
			options.append(child)
	if options.is_empty():
		push_warning("%s has no entrance for '%s'" % [name, id])
		return self
	var watchers := Coop.watchers(get_viewport().get_camera_3d())
	var best := options[0]
	var top := -INF
	for o in options:
		var score := randf() * 3.0
		for watcher in watchers:
			var gap := watcher.global_position.distance_to(o.global_position)
			score -= clampf(gap - 25.0, 0.0, 40.0) * 0.2
			if gap < min_distance:
				score -= 20.0
			if _seen(watcher, o.global_position):
				score -= 30.0 - minf(gap, 20.0) * 0.5
		if not _grounded(o):
			score -= 200.0
		if o == _last_spawn:
			score -= 4.0
		if score > top:
			top = score
			best = o
	_last_spawn = best
	return best

static func _seen(camera: Camera3D, at: Vector3) -> bool:
	var chest := at + Vector3.UP
	if not camera.is_position_in_frustum(chest):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, chest, Layers.WORLD)
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## One who is caught behind a rock, or has lost the way, must not keep a door shut for ever.
func _mind_the_astray() -> void:
	const EVERY := 2.0
	while running and is_inside_tree():
		await get_tree().create_timer(EVERY, false).timeout
		if not running or not is_inside_tree() or Story.in_cutscene or not (lock_doors or flag_on_complete or completed.has_connections()):
			continue
		for e: Enemy in _alive.duplicate():
			if not is_instance_valid(e) or not e.alive or e is Boss or _in_play(e):
				_astray.erase(e)
				continue
			var its: Array = _astray.get_or_add(e, [0.0, 0, 0.0, Vector3.ZERO])
			its[0] = 0.0 if _makes_way(e, its) else its[0] + EVERY
			if its[0] >= ASTRAY:
				its[0] = 0.0
				its[1] += 1
				_bring_back(e, its[1])

## The way left is shorter than it was, however far the player has gone on meanwhile.
func _makes_way(e: Enemy, its: Array) -> bool:
	var before: float = its[2]
	var to: Vector3 = its[3]
	its[2] = e.way_left()
	its[3] = e.agent.target_position
	return before > LONG_WAY and (e.is_hunting() or e.state == Enemy.State.SEARCH) and before + to.distance_to(its[3]) - its[2] > 1.0

## Somebody can see them, or they are close and could come round the corner at any moment.
func _in_play(e: Enemy) -> bool:
	for p in Coop.players():
		var gap := p.global_position.distance_to(e.global_position)
		if gap < 5.0 and e.is_hunting() and e.velocity.length() > 0.5 or gap < 45.0 and e.senses.clear_to(p):
			return true
	return false

func _bring_back(e: Enemy, times: int) -> void:
	var entrances := find_children("*", "Marker3D", true, false)
	if times > 2 or not entrances:
		# Nothing more to be done for this one
		if times > 2:
			e.queue_free()
		else:
			_point_at_player(e, 0.0)
		return
	var spot := _entrance(e.id)
	Sfx.play(spot.cue if spot is SpawnPoint else &"spawn_scrape", spot.global_position, 3.0)
	e.dormant = false
	e.velocity = Vector3.ZERO
	e.global_position = spot.global_position + Vector3.UP * 0.05
	if spot is SpawnPoint and spot.on_surface and e.has_method(&"mount"):
		e.call(&"mount", spot.global_position, spot.global_basis.y.normalized())
	e.reset_physics_interpolation()
	_point_at_player(e, 0.25)

func _complete() -> void:
	done = true
	running = false
	_lock(false)
	if flag_on_complete:
		Game.set_flag(flag_on_complete)
	if objective_on_complete:
		Game.set_objective(objective_on_complete)
	if direct_on_complete:
		Story.direct(direct_on_complete)
	Sfx.play(&"encounter_clear")
	completed.emit()
