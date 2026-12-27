class_name Warden extends Charger
# The island's own defender: pale, plated in front, soft behind. Slow to turn, terrible in a
# straight line. After the truce it walks with the player and fights the brood.

## Nearer than this to somebody it only stands beside, it steps back, until there is that much between them.
const CROWDED := 1.5
const ROOM := 2.2

var _sweep: Attack
var _butt: Attack
var _stepping := false
## Which way it steps back: straight away from them, out of the path of somebody who walks, and another way when a wall is there.
var _aside := Vector3.ZERO

func _configure() -> void:
	id = &"warden"
	faction = WARDEN
	max_health = 640.0
	walk_speed = 1.5
	run_speed = 4.3
	acceleration = 13.0
	turn_speed = 105.0
	mass = 4.0
	stagger_threshold = 170.0
	flinch_threshold = 45.0
	body_radius = 0.8
	body_height = 2.4
	eye_height = 1.9
	ring = 5.0
	blood = &"ichor"
	voice_pitch = 1.14
	voice_carry = 1.25
	gib_count = 8
	senses.sight = 24.0
	senses.angle = 140.0
	_sweep = Attack.make({clip = &"attack_a", damage = 26.0, far = 2.6, reach = 2.0, arc = 150.0, windup = 0.72, recovery = 0.9, cooldown = 1.4, force = 10.0,
		lunge = 7.0, lunge_time = 0.26, tracking = 0.5, weight = 2.0})
	_butt = Attack.make({clip = &"attack_b", damage = 34.0, near = 1.0, far = 3.4, reach = 3.3, arc = 140.0, windup = 1.0, recovery = 1.2, cooldown = 4.0, force = 14.0,
		lunge = 5.0, lunge_time = 0.25, tracking = 0.6})
	charge = Attack.make({clip = &"charge", damage = 38.0, near = 5.0, far = 18.0, reach = 1.5, arc = 130.0, windup = 1.15, cooldown = 5.5, force = 17.0, tracking = 0.85,
		sound = &"warden_roar"})
	attacks = [_sweep, _butt]

func _ready_more() -> void:
	Game.flag_changed.connect(_on_flag)
	_make_way()

## With the truce people walk through it: it is wide, and in a corner it would hold them there.
func _make_way() -> void:
	if alive:
		collision_layer = Layers.SLEEPER if _lying else on_foot()
		collision_mask = Layers.WORLD if Game.flag(&"warden_truce") else Layers.WORLD | Layers.PLAYER

func on_foot() -> int:
	return Layers.SLEEPER if Game.flag(&"warden_truce") else Layers.ENEMY

func _on_flag(flag_id: StringName, value: Variant) -> void:
	if flag_id == &"warden_truce":
		_make_way()
	if flag_id == &"warden_truce" and value and alive:
		Game.measure(id)
		_set_fighting(false)
		if senses.target is Player:
			senses.target = null
			senses.awareness = 0.0
			AttackTokens.release(self)
			_to(State.IDLE)

func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	if _wants_charge(gap) and begin(charge):
		return Vector3.ZERO
	var pick := choose_attack(gap)
	if pick and begin(pick):
		return Vector3.ZERO
	if hold_off(gap):
		face(senses.last_known - global_position, delta)
		return Vector3.ZERO
	return walk_to(senses.last_known, run_speed if gap > 5.0 else lerpf(walk_speed, run_speed, 0.6), delta)

func deal(node: Node3D, a: Attack) -> void:
	super(node, a)
	# Against the small ones it does not tire easily.
	if node is Enemy and _attack == a:
		_rest = 0.0

func _soften(hit: Hit) -> float:
	if hit.part == &"weak" or hit.kind in [&"fire", &"acid"]:
		return hit.damage
	if dazed > 0.0:
		return hit.damage * 0.8
	if _plated(hit):
		ping(hit)
		hit.weak = false
		return hit.damage * _tune(&"armour") * (2.6 if hit.kind in [&"blast", &"arc"] else 1.0)
	return hit.damage * 0.7

## The petals, wherever they are hit, and the mask from the front. Legs and flanks bleed.
func _plated(hit: Hit) -> bool:
	return dazed <= 0.0 and (hit.part == &"armour" or hit.part == &"head" and frontness(hit) > 0.1)

func _bleed(hit: Hit) -> void:
	if not _plated(hit):
		super(hit)

func _react(hit: Hit, damage: float) -> void:
	if _plated(hit):
		hit.stagger *= 0.3
		hit.force = 0.0
	super(hit, damage)

## With the truce it keeps near the player, not underfoot; near whichever of two is closest.
func _tick_idle(delta: float) -> Vector3:
	var own := super(delta)
	if state != State.IDLE or patrol or dormant or not Game.flag(&"warden_truce"):
		return own
	var level := Game.level as Level
	if not level or not level.player:
		return own
	var back := _step_back(delta)
	if _stepping:
		return back
	var friend := Coop.nearest(global_position).global_position
	var gap := flat_distance(friend)
	if gap > 6.0 and gap < 60.0:
		return walk_to(near(friend + (global_position - friend).normalized() * 4.0),
			run_speed if gap > 11.0 else lerpf(walk_speed, run_speed, 0.55), delta)
	return own

func _tick_search(delta: float) -> Vector3:
	if Game.flag(&"warden_truce") and not senses.target:
		var back := _step_back(delta)
		if _stepping:
			return back
		# It heard a friend beside it: no need to go and stand on them
		if Coop.players().any(func(p: Player) -> bool: return flat_distance(p.global_position) < 6.0 and p.global_position.distance_to(senses.last_known) < ROOM):
			senses.last_known = global_position
	return super(delta)

## So that nobody has to look out from inside it.
func _step_back(delta: float) -> Vector3:
	var who: Player
	for p in Coop.players():
		if absf(p.global_position.y - global_position.y) < 2.0 and (not who or flat_distance(p.global_position) < flat_distance(who.global_position)):
			who = p
	var gap := flat_distance(who.global_position) if who else INF
	if gap > (ROOM if _stepping else CROWDED):
		_stepping = false
		return Vector3.ZERO
	var to := (who.global_position - global_position) * Vector3(1, 0, 1)
	var walk := who.velocity * Vector3(1, 0, 1)
	var walks := walk.length() > 1.0
	if not _stepping or walks and _aside.dot(walk.normalized()) > 0.5:
		_stuck = 0.0
		_aside = -to.normalized() if gap > 0.05 else -forward()
		if walks:
			var side := walk.normalized().cross(Vector3.UP)
			_aside = side if side.dot(to) < 0.0 else -side
	_stepping = true
	face(to, delta)
	var step := walk_to(near(global_position + _aside * 1.5), run_speed, delta, false)
	if _stuck > 0.3 or step == Vector3.ZERO:
		_stuck = 0.0
		_aside = _aside.rotated(Vector3.UP, 1.9)
	return step

func can_hook() -> bool:
	return false

func goes_limp(_hit: Hit) -> bool:
	return false
