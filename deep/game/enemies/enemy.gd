class_name Enemy extends CharacterBody3D
# Base of every creature: body, senses, movement, attacks, being hurt and dying.
# Subclasses fill in `_configure()` and `_combat(delta)`.

signal died(enemy: Enemy)
signal alerted(enemy: Enemy)
signal damaged(hit: Hit)
## An attack has begun: its tell is playing.
signal attacking(attack: Attack)

enum State { IDLE, SEARCH, HUNT, ATTACK, RECOVER, STAGGER, SPECIAL, DEAD }

const GRAVITY := 22.0
const PARASITE := &"parasite"
const WARDEN := &"warden"
## How much faster than drawn a creature gets up from the floor.
const GET_UP := 1.5
## The grapple as it is found; a stronger one yanks harder in proportion.
const HOOK_FORCE := 10.0
## Seconds at a shut door before it opens it.
const HANDLE := 1.5
## Seconds after which a hunt that comes no nearer is no fight, how near it is one all the same,
## and how far off even one that is on its way is none yet.
const GONE_COLD := 10.0
const CLOSE := 12.0
const REMOTE := 45.0

@export var id := &"enemy"
@export var faction := PARASITE
## Walk between the Marker3D children of this node while idle.
@export var patrol: Node3D
## Stands motionless until it notices something. Good for corpses that are not.
@export var dormant := false:
	set(on):
		var was := dormant
		dormant = on
		if was and not on and _lying:
			_get_up()

var max_health := 50.0
var walk_speed := 1.6
var run_speed := 5.0
var acceleration := 22.0
var turn_speed := 420.0
var mass := 1.0
var stagger_threshold := 40.0
var flinch_threshold := 12.0
var stagger_time := 0.9
var body_radius := 0.4
var body_height := 1.8
var eye_height := 1.6
var ring := 4.0
var attacks: Array[Attack] = []
var blood := &"blood"
## Keeps the calls of the big ones apart: pitch, and how much further than usual they carry.
var voice_pitch := 1.0
var voice_carry := 1.0
var gib_count := 6
## Fallen backwards, fallen forwards.
var death_clips: Array[StringName] = [&"death_a", &"death_b"]
## For the first of its kind that somebody meets: seconds it takes to make up its mind, and how much
## longer than usual it draws back before it strikes.
var shy := 0.0
var slow_to_strike := 1.0
## Part name to damage it takes before coming off.
var breakable_parts := {}
## Parts that come off whole: part name to the name of its own mesh.
var loose_parts := {}

var health := 50.0
var alive := true
var state := State.IDLE
var state_time := 0.0
var senses := Senses.new()
var model := EnemyModel.new()
var agent := NavigationAgent3D.new()
var wet := 0
var lost := {}

var _attack: Attack
var _attack_time := 0.0
var _lunge_speed := -1.0
var _aim_at := Vector3.ZERO
var _struck := {}
var _cooldowns := {}
var _rest := 0.0
var _poise := 0.0
var _flinch_wait := 0.0
var _slow := 0.0
var _knock := Vector3.ZERO
var _safe := Vector3.ZERO
var _slot := 0.0
var _slot_wait := 0.0
var _path_wait := 0.0
var _near := Vector3.ZERO
var _near_asked := Vector3.INF
var _near_map := 0
var _reaction := 0.0
var _burn := 0.0
var _burn_tick := 0.0
var _burner: Node
var _fighting := false
## Seconds since it saw anybody or came nearer to a player, and the nearest it has been since it last saw one.
var _cold := 0.0
var _nearest := INF
var _search_wait := 0.0
var _patrol_index := 0
var _step := 0.0
var _voice_wait := randf_range(2.0, 7.0)
var _part_damage := {}
var _shape := CollisionShape3D.new()
var _stuck := 0.0
var _gain_time := 0.0
var _gain_from := Vector3.ZERO
var _over := Vector3.INF
var _lying := false
var _rising := 0.0
var _door: Door
var _door_wait := 0.0

func _init() -> void:
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.PLAYER
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_to_group(&"enemy")
	add_to_group(&"combatant")
	_configure()

func _configure() -> void:
	pass

func _ready() -> void:
	max_health *= Tuning.value(&"enemy_health", id)
	health = max_health
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50)
	add_child(model)
	model.setup(self)
	var capsule := CapsuleShape3D.new()
	capsule.radius = body_radius
	capsule.height = maxf(body_height, body_radius * 2.0)
	_shape.shape = capsule
	_shape.position.y = capsule.height * 0.5
	add_child(_shape)
	agent.path_desired_distance = maxf(0.5, body_radius)
	agent.target_desired_distance = 0.5
	agent.path_max_distance = 3.0
	# The usual limit cuts long ways short: a level can have 15,000 polygons.
	agent.path_search_max_polygons = 0
	agent.radius = body_radius * 1.25
	agent.height = body_height
	agent.neighbor_distance = 5.0
	agent.max_neighbors = 6
	agent.time_horizon_agents = 0.7
	agent.max_speed = run_speed * 1.3
	agent.avoidance_enabled = true
	agent.velocity_computed.connect(func(v: Vector3) -> void: _safe = v)
	add_child(agent)
	senses.setup(self)
	_slot = randf() * TAU
	_ready_more()
	if dormant and model.has_clip(&"lie"):
		_lie_down()
	elif dormant:
		model.play(&"spawn", 0.001)
		model.freeze(true)
	if Game.level is Level and Game.level.peace and hostile_to_player():
		queue_free()

func _ready_more() -> void:
	pass

func _exit_tree() -> void:
	senses.close()
	AttackTokens.release(self)
	_set_fighting(false)

func _enter_tree() -> void:
	if is_node_ready():
		senses.setup(self)

# ---- the tick ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not alive:
		_tick_dead(delta)
		return
	if Story.in_cutscene:
		velocity = Vector3(0, velocity.y - GRAVITY * delta, 0)
		move_and_slide()
		return
	# Nobody lives through such a fall, and below the world it would never end
	if velocity.y < -45.0 or global_position.y < -500.0:
		take_hit(Hit.make(99999.0, &"fall", null, global_position, Vector3.UP))
		return
	state_time += delta
	_rest = maxf(_rest - delta, 0.0)
	_flinch_wait = maxf(_flinch_wait - delta, 0.0)
	_slow = maxf(_slow - delta, 0.0)
	_poise = maxf(_poise - 30.0 * delta, 0.0)
	_path_wait -= delta
	for clip: StringName in _cooldowns:
		_cooldowns[clip] -= delta
	_knock = _knock.move_toward(Vector3.ZERO, 24.0 * delta)
	_tick_burn(delta)
	senses.tick(delta)
	_mind_the_fight(delta)
	var wish := Vector3.ZERO
	if _rising > 0.0:
		_rising -= delta
		state_time = 0.0
		_locomote(wish, delta)
		return
	match state:
		State.IDLE: wish = _tick_idle(delta)
		State.SEARCH: wish = _tick_search(delta)
		State.HUNT: wish = _tick_hunt(delta)
		State.ATTACK: wish = _tick_attack(delta)
		State.RECOVER:
			if state_time > _rest_time():
				_to(State.HUNT)
		State.STAGGER:
			if state_time > stagger_time:
				_to(State.HUNT)
		State.SPECIAL: wish = _tick_special(delta)
	if not _moves_itself():
		_locomote(wish, delta)
	_chatter(delta)

func _to(next: State) -> void:
	if next not in [State.ATTACK, State.SPECIAL]:
		AttackTokens.release(self)
	state = next
	state_time = 0.0
	# A barrel or a press can start the hunt without alert() ever being called.
	if is_hunting():
		wake()
		_set_fighting(true)

func is_hunting() -> bool:
	return state in [State.HUNT, State.ATTACK, State.RECOVER, State.STAGGER, State.SPECIAL]

func _tune(key: StringName) -> float:
	return Tuning.value(key, id)

# ---- being unaware -----------------------------------------------------

func _tick_idle(delta: float) -> Vector3:
	if senses.target and senses.awareness >= 1.0:
		alert(senses.target.global_position)
		return Vector3.ZERO
	if senses.awareness > 0.35 and senses.target and not dormant:
		face(senses.target.global_position - global_position, delta, 0.4)
	if patrol and not dormant and patrol.get_child_count() > 0:
		var goal: Node3D = patrol.get_child(_patrol_index % patrol.get_child_count())
		if flat_distance(goal.global_position) < 1.0:
			_search_wait -= delta
			if _search_wait <= 0.0:
				_search_wait = randf_range(1.0, 3.5)
				_patrol_index += 1
			return Vector3.ZERO
		return walk_to(goal.global_position, walk_speed, delta)
	return Vector3.ZERO

func _tick_search(delta: float) -> Vector3:
	if senses.target and senses.awareness >= 1.0 and senses.visible:
		alert(senses.target.global_position)
		return Vector3.ZERO
	if flat_distance(senses.last_known) > 1.4 and _stuck < 1.2:
		return walk_to(senses.last_known, lerpf(walk_speed, run_speed, 0.45), delta)
	_search_wait -= delta
	rotation.y += sin(state_time * 1.7) * delta * 1.3
	if _search_wait <= 0.0:
		_search_wait = randf_range(1.5, 3.0)
		_stuck = 0.0
		if state_time > 12.0:
			senses.awareness = 0.0
			_set_fighting(false)
			_to(State.IDLE)
		else:
			senses.last_known = reachable(global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
	return Vector3.ZERO

## A sound worth knowing about. `clarity` is 0..1.
func heard(at: Vector3, source: Node, clarity: float) -> void:
	if is_hunting():
		if not senses.visible and (not senses.target or source == senses.target or senses.stale > 1.0):
			senses.place(at)
		return
	senses.awareness = minf(senses.awareness + 0.25 + clarity * 0.6, 1.0)
	if dormant:
		wake()
	senses.last_known = at
	_search_wait = 1.5
	if state != State.SEARCH:
		_to(State.SEARCH)
		if _rising <= 0.0:
			model.play(&"alert")
		speak(&"notice")

## Become certain of a hostile and tell friends.
func alert(at: Vector3, tell := true) -> void:
	if not alive:
		return
	wake()
	senses.place(at)
	senses.awareness = 1.0
	if is_hunting():
		return
	_to(State.HUNT)
	_reaction = _tune(&"reaction") * randf_range(0.8, 1.4)
	_rest = maxf(_rest, shy)
	_set_fighting(true)
	if _rising <= 0.0:
		model.play(&"alert")
	speak(&"alert")
	alerted.emit(self)
	if not tell:
		return
	for other: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if other != self and other.alive and other.faction == faction and not other.is_hunting() \
				and other.global_position.distance_to(global_position) < 15.0:
			other.told(at, randf_range(0.15, 0.7))

func told(at: Vector3, delay: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	if is_inside_tree() and alive:
		if not senses.target:
			senses._clock = 0.0
		alert(at, false)

func wake() -> void:
	if not dormant:
		return
	var lay := _lying
	dormant = false
	if not lay:
		model.freeze(false)
		model.play(&"spawn")

## What it is to others once it is up.
func on_foot() -> int:
	return Layers.ENEMY

## On the floor it is in nobody's way.
func _lie_down() -> void:
	_lying = true
	collision_layer = Layers.SLEEPER
	model.hold(&"lie")

func _get_up() -> void:
	_lying = false
	collision_layer = on_foot()
	_rising = model.length(&"spawn") / GET_UP
	model.play(&"spawn", GET_UP)

## Just let in by an encounter.
func arrive() -> void:
	model.play(&"spawn")

## One that hunts out of sight and gets no nearer keeps no fight going: no music, and you may rest and save.
func _mind_the_fight(delta: float) -> void:
	var gap := INF
	for p in Coop.players():
		gap = minf(gap, p.global_position.distance_to(global_position))
	if senses.visible or gap < CLOSE or gap < minf(_nearest - 1.0, REMOTE):
		_nearest = gap
		_warm()
		return
	_cold += delta
	if _cold >= GONE_COLD:
		_set_fighting(false)

func _warm() -> void:
	var was := _cold
	_cold = 0.0
	if was >= GONE_COLD and is_hunting():
		_set_fighting(true)

func _set_fighting(on: bool) -> void:
	on = on and _cold < GONE_COLD
	if on == _fighting:
		return
	_fighting = on
	if on and hostile_to_player():
		Game.enter_combat(self)
	else:
		Game.leave_combat(self)

# ---- hunting -----------------------------------------------------------

func _tick_hunt(delta: float) -> Vector3:
	if not senses.target:
		if senses.stale > 1.0:
			_search_wait = 1.0
			_to(State.SEARCH)
		return Vector3.ZERO
	if senses.stale > _memory():
		senses.awareness = 0.4
		_search_wait = 1.0
		_to(State.SEARCH)
		return Vector3.ZERO
	_reaction -= delta
	if _reaction > 0.0:
		face(senses.last_known - global_position, delta)
		return Vector3.ZERO
	return _combat(delta)

func _memory() -> float:
	return senses.memory

## Default fight: close in by a flank, wait for a token on the ring, strike, step back.
func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	var pick := choose_attack(gap)
	if pick and begin(pick):
		return Vector3.ZERO
	if senses.visible and gap < ring + 2.0 and not _may_press():
		return circle(delta)
	return walk_to(flank_point(gap), run_speed, delta)

## Whether this one should close in rather than wait its turn.
func _may_press() -> bool:
	return _rest <= 0.0 and AttackTokens.count(senses.target) < int(Tuning.value(&"melee_tokens"))

func choose_attack(gap: float) -> Attack:
	if _rest > 0.0 or not senses.visible or absf(senses.target.global_position.y - global_position.y) > 2.6:
		return null
	var options: Array[Attack] = []
	var total := 0.0
	for a in attacks:
		if gap >= a.near and gap <= a.far + _target_radius() and _cooldowns.get(a.clip, 0.0) <= 0.0 and _allowed(a):
			options.append(a)
			total += a.weight
	var roll := randf() * total
	for a in options:
		roll -= a.weight
		if roll <= 0.0:
			return a
	return null

func _allowed(_a: Attack) -> bool:
	return true

func _target_radius() -> float:
	return senses.target.aim_radius() if senses.target else 0.35

## Where to run: straight in, or bending round to the side when others hold the front.
func flank_point(gap: float) -> Vector3:
	var goal := senses.last_known
	if gap < 3.0 or randf() > 2.0:
		return goal
	var bend := _tune(&"flank") * clampf((gap - 2.0) / 9.0, 0.0, 1.0)
	var side := Vector3(cos(_slot), 0, sin(_slot)) * ring * 1.6 * bend
	return near(goal + side)

## Prowl round the target at ring distance, keeping eyes on it.
func circle(delta: float) -> Vector3:
	_slot_wait -= delta
	if _slot_wait <= 0.0:
		_slot_wait = randf_range(1.1, 2.4)
		var away := global_position - senses.last_known
		var now := atan2(away.z, away.x)
		_slot = now + randf_range(0.5, 1.3) * (1.0 if randf() < 0.5 else -1.0)
		# Drift towards the target's back.
		if randf() < _tune(&"flank") and senses.target is Player:
			var behind := Basis(Vector3.UP, (senses.target as Player).view.yaw).z
			_slot = lerp_angle(now, atan2(behind.z, behind.x), 0.6)
	var spot := near(senses.last_known + Vector3(cos(_slot), 0, sin(_slot)) * ring)
	var move := Vector3.ZERO
	if flat_distance(spot) > 0.7:
		move = walk_to(spot, lerpf(walk_speed, run_speed, 0.42), delta, false)
	face(senses.last_known - global_position, delta)
	return move

# ---- attacking ---------------------------------------------------------

func begin(a: Attack) -> bool:
	if a.needs_token and not AttackTokens.request(senses.target, self):
		return false
	_attack = a
	_attack_time = 0.0
	_lunge_speed = -1.0
	_struck.clear()
	_to(State.ATTACK)
	var windup := _windup(a)
	model.play_attack(a.clip, windup)
	model.tell(windup)
	attacking.emit(a)
	voice(a.sound if a.sound else StringName("%s_tell" % id), global_position + Vector3.UP, 2.0)
	return true

func _windup(a: Attack) -> float:
	return a.windup * _tune(&"windup") * slow_to_strike

func _tick_attack(delta: float) -> Vector3:
	var a := _attack
	_attack_time += delta
	var windup := _windup(a)
	if senses.target and _attack_time < windup * a.tracking:
		_aim_at = _predict(windup - _attack_time)
		face(_aim_at - global_position, delta)
	var since := _attack_time - windup
	if a.second > 0.0 and since > a.active:
		# The follow-up turns after its target, but not fast.
		if since < a.second * 0.7 and senses.target:
			face(_predict(a.second - since) - global_position, delta, 0.5)
		if since < a.second:
			_struck.clear()
		since -= a.second
	if since >= 0.0 and since <= maxf(a.active, delta):
		_strike(a)
	if _attack_time > windup + a.second + maxf(a.active, delta):
		_finish_attack(a)
		return Vector3.ZERO
	if a.lunge > 0.0 and _attack_time > windup - a.lunge_time and _attack_time < windup + a.active:
		if _lunge_speed < 0.0 and senses.target:
			# Reach for where the target will be, no further than this attack can. The direction
			# was settled earlier, so stepping aside works and backing straight off does not.
			var ahead := (_predict(a.lunge_time) - global_position).dot(forward())
			_lunge_speed = clampf((ahead - maxf(a.reach * 0.5, body_radius * 1.7)) / maxf(a.lunge_time - 0.05, 0.05), 0.0, a.lunge)
		return forward() * maxf(_lunge_speed, 0.0)
	return Vector3.ZERO

## Where the target will be in `time` seconds, as well as this difficulty can guess.
func _predict(time: float) -> Vector3:
	var at := senses.target.global_position
	var body := senses.target as CharacterBody3D
	if body:
		at += (body.velocity * Vector3(1, 0, 1)).limit_length(6.0) * time * _tune(&"lead")
	return at

func _finish_attack(a: Attack) -> void:
	_cooldowns[a.clip] = a.cooldown * _tune(&"cooldown") * randf_range(0.8, 1.25)
	_rest = a.recovery
	_to(State.RECOVER)

func _rest_time() -> float:
	return _attack.recovery if _attack else 0.5

func _strike(a: Attack) -> void:
	for node: Node3D in get_tree().get_nodes_in_group(&"combatant"):
		if node == self or _struck.has(node) or not node.targetable() or not hostile_to(node):
			continue
		if not _touches(a, node) or not senses.clear_to(node):
			continue
		_struck[node] = true
		deal(node, a)

## Whether a blow that lands now would land on `node`.
func _touches(a: Attack, node: Node3D) -> bool:
	var to := node.global_position - global_position
	var gap := Vector2(to.x, to.z).length()
	if gap > a.reach + node.aim_radius() or to.y > a.height or to.y < -1.6:
		return false
	return gap <= 0.6 or forward().dot(Vector3(to.x, 0, to.z).normalized()) >= cos(deg_to_rad(a.arc * 0.5))

func deal(node: Node3D, a: Attack) -> void:
	var dir := (node.global_position - global_position).normalized()
	var damage := a.damage * (_tune(&"enemy_damage") if node is Player else 1.0)
	var hit := Hit.make(damage, a.kind, self, node.aim_point(), dir, a.force)
	hit.stagger = a.damage * 1.5
	node.take_hit(hit)
	Sfx.play(StringName("%s_hit" % id), node.aim_point())

func _tick_special(_delta: float) -> Vector3:
	return Vector3.ZERO

## True while a subclass drives the body directly, as when crawling on a ceiling.
func _moves_itself() -> bool:
	return false

# ---- movement ----------------------------------------------------------

func forward() -> Vector3:
	return -global_basis.z

func flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()

func reachable(at: Vector3) -> Vector3:
	var map := agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return at
	var point := NavigationServer3D.map_get_closest_point(map, at)
	# A level's ways are read in beside the game, for seconds in a big one; until then all is at the origin.
	return at if point == Vector3.ZERO else point

## The same for a goal that shifts all the time. The answer costs up to 1.6 ms on a big map, and walk_to only takes a new one now and then,
## so in between, or while the goal is where it was, the last answer stands.
func near(at: Vector3) -> Vector3:
	var known := NavigationServer3D.map_get_iteration_id(agent.get_navigation_map())
	if known != _near_map or _near_asked == Vector3.INF or (_path_wait <= 0.0 and _near_asked.distance_squared_to(at) > 0.2):
		_near_map = known
		_near_asked = at
		_near = reachable(at)
	return _near

## Metres still to walk along the way it is on.
func way_left() -> float:
	var way := agent.get_current_navigation_path()
	var at := global_position
	var left := 0.0
	for i in range(agent.get_current_navigation_path_index(), way.size()):
		left += at.distance_to(way[i])
		at = way[i]
	return left

## Close enough to swing: stand off instead of climbing on to the target.
func hold_off(gap: float) -> bool:
	return senses.visible and gap < body_radius + _target_radius() + 0.9

## Velocity towards a point along the navigation mesh. Turns to face the way it goes.
func walk_to(goal: Vector3, speed: float, delta: float, look := true) -> Vector3:
	if _path_wait <= 0.0:
		# A long way off, or out of reach, a search is dear and a late answer does no harm.
		_path_wait = clampf(global_position.distance_to(goal) * 0.012, 0.16, 0.8) * randf_range(1.0, 1.5)
		if agent.get_final_position().distance_to(agent.target_position) > 2.0:
			_path_wait = maxf(_path_wait, 0.7)
		if agent.target_position.distance_squared_to(goal) > 0.2:
			agent.target_position = goal
	var next := goal
	if NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) > 0:
		next = agent.get_next_path_position()
	var dir := (next - global_position) * Vector3(1, 0, 1)
	if dir.length() < 0.12:
		dir = (goal - global_position) * Vector3(1, 0, 1)
		if dir.length() < 0.3:
			return Vector3.ZERO
	dir = dir.normalized()
	if look:
		face(dir, delta)
	return dir * speed * _tune(&"speed") * _limp()

func _limp() -> float:
	return (0.7 if _slow > 0.0 else 1.0) * (0.72 if wet > 0 else 1.0)

func face(dir: Vector3, delta: float, rate := 1.0) -> void:
	if Vector2(dir.x, dir.z).length() < 0.01:
		return
	var want := atan2(-dir.x, -dir.z)
	rotation.y = rotate_toward(rotation.y, want, deg_to_rad(turn_speed) * rate * delta)

func _locomote(wish: Vector3, delta: float) -> void:
	agent.velocity = wish
	# Avoidance answers a tick late; only trust it while actually walking about.
	var flat := _safe if wish.length() > 0.1 and state in [State.HUNT, State.SEARCH, State.IDLE] else wish
	var now := Vector3(velocity.x, 0, velocity.z) - _knock
	var rate := acceleration * (4.0 if state == State.ATTACK else 1.0)
	now = now.move_toward(flat, rate * delta)
	velocity = Vector3(now.x, velocity.y - GRAVITY * delta, now.z) + _knock
	if is_on_floor():
		StepMove.climb(self, now * delta, 0.42)
	var before := global_position
	if _over != Vector3.INF and state in [State.HUNT, State.SEARCH, State.IDLE]:
		global_position = before.move_toward(_over, maxf(flat.length(), 1.0) * delta)
		velocity.y = 0.0
		if global_position.is_equal_approx(_over):
			_over = Vector3.INF
	else:
		_over = Vector3.INF
		move_and_slide()
		_try_door(wish, delta)
	var moved := (global_position - before).length() / delta
	_notice_stuck(wish.length() > 1.0, delta)
	model.move(Vector3(velocity.x, 0, velocity.z).length() if state != State.STAGGER else 0.0, delta)
	_footfalls(moved, delta)

## Ground gained over a third of a second, so that bobbing on the spot counts as stuck too.
func _notice_stuck(trying: bool, delta: float) -> void:
	_gain_time += delta
	if _gain_time < 0.35:
		return
	_stuck = _stuck + _gain_time if trying and flat_distance(_gain_from) < 0.12 else 0.0
	_gain_time = 0.0
	_gain_from = global_position
	if _stuck > 0.0:
		_find_way_over()

## Cave floors have edges a capsule can wedge on. Slide over them to the next point of the path,
## but never through a door, a wall or somebody.
func _find_way_over() -> void:
	_over = Vector3.INF
	if agent.is_navigation_finished():
		return
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() is CharacterBody3D:
			return
	var next := agent.get_next_path_position()
	var chest := Vector3.UP * minf(body_height * 0.6, 1.2)
	var ray := PhysicsRayQueryParameters3D.create(global_position + chest, next + chest, Layers.WORLD)
	if absf(next.y - global_position.y) < 1.4 and not get_world_3d().direct_space_state.intersect_ray(ray):
		# A long stretch needs only its first metre and a half.
		_over = global_position + (next - global_position).limit_length(1.5)

## A shut door in the way of a hunt holds nobody up for long.
func _try_door(wish: Vector3, delta: float) -> void:
	if is_instance_valid(_door):
		_door_wait -= delta
		if state != State.HUNT or not _door.yields() or flat_distance(_door.global_position) > _door.size.x * 0.5 + 1.5:
			_door = null
		elif _door_wait <= 0.0:
			_door.open()
			_door = null
		return
	if state != State.HUNT or wish.length() < 0.5:
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as Node
		if body and body.is_in_group(&"nav_ignore") and hit.get_normal().dot(wish.normalized()) < -0.4:
			_door = Door.of(body)
			if _door and _door.yields():
				_door_wait = _at_door()
				return
			_door = null

## The sound of it at a door, and how long that takes.
func _at_door() -> float:
	voice(&"spanner_hit_metal", eye_position(), 3.0)
	speak(&"hunt")
	return HANDLE

func _footfalls(speed: float, delta: float) -> void:
	_step += speed * delta
	if _step > _stride() and is_on_floor():
		_step = 0.0
		voice(StringName("%s_step" % id), global_position, -6.0 if speed < 3.0 else 0.0)
		_heavy_step()

func _stride() -> float:
	return body_height * 0.9

func _heavy_step() -> void:
	pass

func _chatter(delta: float) -> void:
	_voice_wait -= delta
	if _voice_wait <= 0.0:
		_voice_wait = randf_range(3.0, 7.0) if is_hunting() else randf_range(6.0, 14.0)
		if not dormant:
			speak(&"idle" if not is_hunting() else &"hunt")

func speak(what: StringName) -> void:
	voice(StringName("%s_%s" % [id, what]), eye_position())

## A sound of its own body, in its own register.
func voice(sound: StringName, at: Vector3, volume_db := 0.0) -> void:
	Sfx.play(sound, at, volume_db, voice_pitch, voice_carry)

# ---- being a target ----------------------------------------------------

func eye_position() -> Vector3:
	return global_position + Vector3.UP * eye_height

func aim_point() -> Vector3:
	return global_position + Vector3.UP * body_height * 0.6

func aim_radius() -> float:
	return body_radius

func targetable() -> bool:
	return alive and not dormant

func is_wet() -> bool:
	return wet > 0

func hostile_to(other: Node) -> bool:
	var theirs: StringName = other.faction if other is Enemy else Player.FACTION
	if theirs == faction:
		return false
	if faction == WARDEN and theirs == Player.FACTION or faction == Player.FACTION and theirs == WARDEN:
		return not Game.flag(&"warden_truce")
	return true

## Mid-air or mid-charge: dangerous though no longer winding up.
func is_charging() -> bool:
	return false

func hostile_to_player() -> bool:
	return faction != WARDEN or not Game.flag(&"warden_truce")

func can_hook() -> bool:
	return alive and mass <= 1.2

func hook_point() -> Vector3:
	return aim_point()

## Caught by the grapple: small things are yanked off their feet towards the hook.
func hooked(hit: Hit) -> void:
	if Coop.relay(self, hit, &"hooked"):
		return
	take_hit(hit)
	if alive:
		_knock = hit.direction * Vector3(1, 0, 1) * 13.0 * hit.force / HOOK_FORCE
		velocity.y = 4.5
		floor_snap_length = 0.0
		stagger()
		await get_tree().create_timer(0.5, false).timeout
		floor_snap_length = 0.45

# ---- being hurt --------------------------------------------------------

func take_hit(hit: Hit) -> void:
	if not alive or Coop.relay(self, hit):
		return
	if hit.source is Enemy and hit.source != self and not hostile_to(hit.source) and hit.kind not in [&"blast", &"acid"]:
		return
	if hit.source is Player and not hostile_to_player():
		return
	if hit.kind == &"acid" and faction == PARASITE and not hit.source is Player:
		return
	var damage := minf(_soften(hit), _spare())
	health -= damage
	damaged.emit(hit)
	if hit.source is Player:
		_warm()
	_bleed(hit)
	if &"ignite" in hit.effects and (hit.weak or hit.kind == &"fire"):
		_burn = 3.0
		_burner = hit.source
	if is_instance_valid(hit.source) and hit.source is Node3D and hit.source.has_method("targetable") and hostile_to(hit.source):
		if not senses.target or hit.source is Player or not senses.visible:
			senses.target = hit.source
		alert((hit.source as Node3D).global_position)
	_hurt_part(hit, damage)
	if health <= 0.0:
		_die(hit)
	else:
		wake()
		_react(hit, damage)
	if is_instance_valid(hit.source) and hit.source.has_method("report_hit"):
		hit.source.report_hit(hit, not alive)

## Damage after armour. Subclasses override.
func _soften(hit: Hit) -> float:
	return hit.damage

## Most health one hit may take. Bosses stop at the edge of a phase.
func _spare() -> float:
	return INF

func _bleed(hit: Hit) -> void:
	if hit.kind in [&"acid", &"fire"]:
		return
	# A hitbox gives the part rather than a texture coordinate. Use the covered
	# body pieces for workwear and the plates for pale shell fragments.
	var finish := &"flesh"
	# A skitter's head has a damage bonus but still wears a hard cap.
	if not hit.weak or (id == &"skitter" and hit.part == &"head"):
		if id == &"host" and hit.part in [&"body", &"leg_l", &"leg_r", &"arm_r"]:
			finish = &"lint"
		elif id in [&"skitter", &"spitter", &"warden", &"stalker"] or hit.part in [&"armour", &"arm_l"]:
			finish = StringName("flake_" + String(id))
			if not ParticleKit.SHELL.has(finish):
				finish = &"flakes"
	Fx.spray(hit.position, hit.direction, blood, 1.35 if hit.weak or hit.kind == &"melee" else 0.9, finish, hit.weak)
	Sfx.play(&"hit_weak" if hit.weak else &"hit_flesh", hit.position)

func _react(hit: Hit, damage: float) -> void:
	# Once committed to a blow only a weak-point hit or something heavy breaks it off.
	var braced := 0.45 if state == State.ATTACK and not hit.weak and hit.stagger < 30.0 else 1.0
	_poise += (damage * 0.5 + hit.stagger) * (1.7 if hit.weak else 1.0) * braced / _tune(&"stagger")
	if hit.force > 0.0:
		_knock += hit.direction * Vector3(1, 0, 1) * hit.force / mass * 0.55
		_knock = _knock.limit_length(9.0)
	if _poise >= stagger_threshold:
		stagger()
	elif _poise >= flinch_threshold and _flinch_wait <= 0.0:
		_flinch_wait = 0.35
		_slow = 0.3
		model.flinch(hit)
		speak(&"hurt")
	elif hit.kind not in [&"acid", &"fire", &"arc"]:
		model.jolt(hit)

func stagger() -> void:
	if not alive or _rising > 0.0 or state == State.STAGGER and state_time < 0.4:
		return
	_poise = 0.0
	_cooldowns[&"any"] = 0.0
	_attack = null
	_to(State.STAGGER)
	model.play(&"stagger")
	speak(&"stagger")

func _tick_burn(delta: float) -> void:
	if _burn <= 0.0:
		return
	_burn -= delta
	_burn_tick -= delta
	if _burn_tick <= 0.0:
		_burn_tick = 0.35
		Fx.burst(&"embers", aim_point(), Vector3.UP, 0.35)
		var source: Node = _burner if is_instance_valid(_burner) else null
		take_hit(Hit.make(4.5, &"fire", source, aim_point(), Vector3.UP))

func _hurt_part(hit: Hit, damage: float) -> void:
	if not breakable_parts.has(hit.part) or lost.has(hit.part):
		return
	_part_damage[hit.part] = _part_damage.get(hit.part, 0.0) + damage * (1.6 if hit.kind in [&"pellet", &"blast"] else 1.0)
	if _part_damage[hit.part] >= breakable_parts[hit.part]:
		lose(hit.part, hit)

func lose(part: StringName, hit: Hit) -> void:
	lost[part] = true
	model.detach(part, hit.direction)
	Fx.gibs(model.part_position(part), hit.direction, 3, blood == &"ichor", 4.0)
	Sfx.play(&"limb_off", hit.position)
	_poise = stagger_threshold
	_lost_part(part)

func _lost_part(_part: StringName) -> void:
	pass

# ---- dying -------------------------------------------------------------

func _die(hit: Hit) -> void:
	alive = false
	health = 0.0
	_to(State.DEAD)
	AttackTokens.release(self)
	_set_fighting(false)
	senses.close()
	collision_layer = 0
	collision_mask = Layers.WORLD
	agent.avoidance_enabled = false
	model.disable_hitboxes()
	if hit.source is Player:
		Game.stats.kills += 1
		if faction != WARDEN:
			Game.measure(id)
		if Arsenal.spent(Coop.supplies(hit.source)) and is_inside_tree():
			# Nobody is left with only the spanner for long.
			Pickup.drop(get_parent(), aim_point(), &"rivets", 6)
		elif hit.weak:
			_reward(hit)
	speak(&"death")
	if _overkill(hit):
		Fx.gibs(aim_point(), hit.direction, gib_count + 4, blood == &"ichor", 7.0)
		Sfx.play(&"gib_burst", aim_point())
		model.hide()
		get_tree().create_timer(0.6, false).timeout.connect(queue_free)
	else:
		velocity = _knock + hit.direction * hit.force * 0.4
		model.die(hit)
		Corpses.add(self)
	_dying(hit)
	# Those who came in later belong to nobody, and do not come back
	if owner and Game.level is Level and Game.level.is_ancestor_of(self):
		Game.level.note_dead(self)
	died.emit(self)

func _dying(_hit: Hit) -> void:
	pass

## Whether the body falls by physics or by its death clip.
func goes_limp(_hit: Hit) -> bool:
	return true

func death_clip(hit: Hit) -> StringName:
	var forwards := forward().dot(hit.direction) > 0.0
	return death_clips[1 if forwards and death_clips.size() > 1 and model.has_clip(death_clips[1]) else 0]

func _overkill(hit: Hit) -> bool:
	return mass < 0.6 and hit.kind in [&"pellet", &"blast"] or hit.kind == &"blast" and hit.damage > max_health * 0.6

## Clean kills give rivets back: accuracy pays for itself.
func _reward(hit: Hit) -> void:
	if hit.kind != &"rivet" or not is_inside_tree():
		return
	Pickup.drop(get_parent(), aim_point(), &"rivets", int(Tuning.value(&"clean_kill_ammo")))

func _tick_dead(delta: float) -> void:
	velocity = Vector3(move_toward(velocity.x, 0, 14.0 * delta), velocity.y - GRAVITY * delta, move_toward(velocity.z, 0, 14.0 * delta))
	if not is_on_floor() or velocity.length() > 0.3:
		move_and_slide()
