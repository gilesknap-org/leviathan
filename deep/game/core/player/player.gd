class_name Player extends CharacterBody3D
# Marlow. Owns health and the parts that do the work: motor, view, arsenal, interact, sound.

signal health_changed(value: float)
## `angle` is where it came from, radians clockwise from straight ahead.
signal hurt(amount: float, angle: float, hit: Hit)
signal healed
signal died(hit: Hit)
signal control_changed(on: bool)
signal sensed(point: Vector3, distance: float)
signal hit_landed(hit: Hit, killed: bool)

const MAX_HEALTH := 100.0
const FACTION := &"player"

var health := MAX_HEALTH
var alive := true
var controlled := true
## The tick at which a menu closed over them. The press that closed it is not meant for the game.
var back_at := -10
var motor := PlayerMotor.new()
var view := PlayerView.new()
var arsenal := Arsenal.new()
var interact := PlayerInteract.new()
var sound := PlayerSound.new()
## Set by tests and the arena's debug panel.
var invulnerable := false

var _healing := 0.0
var _heal_time := 0.0
var _acid := 0.0
var _burst := 0.0

func just_back() -> bool:
	return Engine.get_physics_frames() <= back_at + 2

func _init() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.ENEMY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_ADD_UPWARD_VELOCITY
	add_to_group(&"player")
	add_to_group(&"combatant")

func _ready() -> void:
	motor.setup(self)
	for part: Node in [motor, view, arsenal, interact, sound]:
		add_child(part)
	view.setup(self)
	arsenal.setup(self)
	interact.setup(self)
	sound.setup(self)
	health = Game.loadout.health
	if health <= 0.0:
		health = MAX_HEALTH
	view.set_facing(global_rotation.y)
	global_rotation = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = Vector3(velocity.x * 0.9, velocity.y - 20.0 * delta, velocity.z * 0.9)
		move_and_slide()
		motor.eye_was = motor.eye
		return
	motor.tick(delta)
	interact.tick(delta)
	arsenal.tick(delta)
	_heal(delta)
	if controlled:
		if Input.is_action_just_pressed(&"lamp"):
			view.toggle_lamp()
		if Input.is_action_just_pressed(&"heal"):
			inject()
		if Input.is_action_just_pressed(&"sense"):
			sense()
	if global_position.y < -500.0:
		take_hit(Hit.make(9999.0, &"fall", self, global_position, Vector3.UP))

# ---- control -----------------------------------------------------------

func set_control(on: bool) -> void:
	if controlled == on:
		return
	controlled = on
	if not on:
		velocity = Vector3(0, velocity.y, 0)
		arsenal.relax()
	control_changed.emit(on)

func place(at: Transform3D) -> void:
	global_position = at.origin
	velocity = Vector3.ZERO
	view.set_facing(at.basis.get_euler().y)
	reset_physics_interpolation()
	view.follow()

## Pulse the lamp and point the way to the objective, briefly, because the player asked.
func sense() -> void:
	view.pulse()
	Sfx.play(&"sense")
	var best := objective()
	if best:
		sensed.emit(_way_to(best.global_position), global_position.distance_to(best.global_position))
	else:
		sensed.emit(Vector3.INF, 0.0)

## The nearest place the objective can be got on with, or null.
func objective() -> Node3D:
	var best: Node3D
	for m: Node3D in get_tree().get_nodes_in_group(&"objective"):
		if m.active and (not best or global_position.distance_to(m.global_position) < global_position.distance_to(best.global_position)):
			best = m
	return best

## Where to turn for somewhere: the first corner of the way there on foot. Straight at it if it is
## close, or if nobody could walk it.
func _way_to(at: Vector3) -> Vector3:
	const AHEAD := 5.0
	if global_position.distance_to(at) < AHEAD:
		return at
	var query := NavigationPathQueryParameters3D.new()
	query.map = get_world_3d().navigation_map
	query.start_position = global_position
	query.target_position = at
	query.path_search_max_polygons = 0
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	var path := result.path
	if path.size() < 2:
		return at
	var short := path[-1] - at
	if Vector2(short.x, short.z).length() > 2.5 or absf(short.y) > 2.5:
		return at
	var gone := 0.0
	for i in range(1, path.size()):
		gone += path[i].distance_to(path[i - 1])
		if gone >= AHEAD:
			return path[i]
	return at

# ---- as a target -------------------------------------------------------

func eye_position() -> Vector3:
	return global_position + Vector3.UP * motor.eye

func aim_point() -> Vector3:
	return global_position + Vector3.UP * motor.height * 0.62

func aim_radius() -> float:
	return 0.35

func targetable() -> bool:
	return alive

func faction() -> StringName:
	return FACTION

# ---- health ------------------------------------------------------------

func take_hit(hit: Hit) -> void:
	if not alive or invulnerable or Story.in_cutscene:
		return
	var damage := hit.damage
	if hit.source == self:
		damage *= 0.45 if hit.kind == &"blast" else 1.0
	# A blow that would kill from good health leaves a sliver instead.
	var grace := Tuning.value(&"grace_health")
	if hit.kind != &"fall" and health > 55.0 and damage >= health and grace > 0.0:
		damage = health - grace
	health = maxf(health - damage, 0.0)
	Game.stats.damage_taken += damage
	Game.loadout.health = health
	var flat := hit.direction * Vector3(1, 0, 1)
	var from := -flat if flat.length() > 0.01 else view.forward()
	var local := Basis(Vector3.UP, view.yaw).inverse() * from
	if hit.force > 0.0:
		motor.push(flat.normalized() * hit.force + Vector3.UP * (2.5 if hit.force > 8.0 else 0.0))
	if hit.kind == &"acid":
		_acid -= damage
		if _acid <= 0.0:
			_acid = 6.0
			Sfx.play(&"player_burn", null, -4.0)
			Settings.rumble(0.5, 0.1, 0.12)
	else:
		view.add_trauma(clampf(damage / 40.0, 0.18, 0.8))
		view.kick(randf_range(-1.0, 2.0) * damage * 0.06, signf(local.x) * damage * -0.08)
		Sfx.play(&"player_hurt", null, 0.0)
		Settings.rumble(clampf(damage / 40.0, 0.2, 0.8), clampf(damage / 25.0, 0.35, 1.0), 0.22)
	hurt.emit(damage, atan2(local.x, -local.z), hit)
	health_changed.emit(health)
	if health <= 0.0:
		_die(hit)

func _die(hit: Hit) -> void:
	alive = false
	controlled = false
	arsenal.relax()
	Settings.rumble(1.0, 1.0, 0.6)
	Sfx.play(&"player_death")
	control_changed.emit(false)
	died.emit(hit)

func inject() -> bool:
	if Game.loadout.injectors <= 0 or health >= MAX_HEALTH - 0.5 or _healing > 0.0 or not alive:
		if alive and controlled:
			Sfx.play(&"ui_deny")
		return false
	Game.loadout.injectors -= 1
	Game.loadout.changed.emit()
	_healing = Tuning.value(&"injector_heal")
	_heal_time = 1.0
	arsenal.gesture(&"injector")
	Sfx.play(&"injector")
	healed.emit()
	return true

func _heal(delta: float) -> void:
	if _healing <= 0.0:
		return
	var step := minf(Tuning.value(&"injector_heal") * delta, _healing)
	_healing -= step
	health = minf(health + step, MAX_HEALTH)
	Game.loadout.health = health
	health_changed.emit(health)

## Raise health to at least this.
func top_up(to: float) -> void:
	if not alive:
		return
	if health < to:
		health = to
		health_changed.emit(health)
	Game.loadout.health = health

## Weapons report confirmed hits here, for markers and rumble.
func report_hit(hit: Hit, killed: bool) -> void:
	Game.stats.hits += 1
	hit_landed.emit(hit, killed)
