class_name Spitter extends Enemy
# Bloated artillery. Keeps its distance and a line of sight, swells, lobs acid. The sac is the
# weak point and bursts over everything near it.

const NEAREST := 7.0
const FARTHEST := 17.0

var _spit: Attack
var _heave: Attack
var _volley := 0
var _perch := Vector3.INF
var _perch_wait := 0.0

func _configure() -> void:
	id = &"spitter"
	max_health = 70.0
	walk_speed = 1.3
	run_speed = 3.9
	acceleration = 14.0
	turn_speed = 200.0
	mass = 1.5
	stagger_threshold = 40.0
	stagger_time = 1.2
	body_radius = 0.48
	body_height = 1.55
	eye_height = 1.3
	ring = 10.0
	gib_count = 9
	senses.sight = 28.0
	senses.angle = 150.0
	_spit = Attack.make({clip = &"spit", damage = 13.0, near = 4.0, far = 21.0, windup = 0.95, active = 0.0, recovery = 1.1, cooldown = 1.0,
		tracking = 1.0, needs_token = false, sound = &"spitter_swell"})
	_heave = Attack.make({clip = &"attack_a", damage = 14.0, far = 2.0, reach = 2.2, arc = 120.0, windup = 0.6, recovery = 1.0, cooldown = 2.0, force = 9.0})
	attacks = [_heave]

func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	var pick := choose_attack(gap)
	if pick and begin(pick):
		return Vector3.ZERO
	if senses.visible and _rest <= 0.0 and _cooldowns.get(&"spit", 0.0) <= 0.0 and gap > _spit.near and gap < _spit.far \
			and AttackTokens.request(senses.target, self, true):
		_volley = int(_tune(&"volley"))
		begin(_spit)
		return Vector3.ZERO
	_perch_wait -= delta
	if _perch_wait <= 0.0 or _perch == Vector3.INF:
		_perch_wait = randf_range(1.6, 3.0)
		_perch = _find_perch(gap)
	if flat_distance(_perch) < 0.8:
		face(senses.last_known - global_position, delta)
		return Vector3.ZERO
	var backing := gap < NEAREST
	var move := walk_to(_perch, run_speed if backing else lerpf(walk_speed, run_speed, 0.6), delta, not senses.visible)
	if senses.visible:
		face(senses.last_known - global_position, delta)
	return move

## A spot at spitting range that can see the target, away from other spitters.
func _find_perch(gap: float) -> Vector3:
	var best := global_position
	var top := -INF
	var space := get_world_3d().direct_space_state
	for i in 9:
		var at := global_position if i == 0 else reachable(global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)))
		var far := Vector2(at.x - senses.last_known.x, at.z - senses.last_known.z).length()
		var score := -absf(far - 12.0) - at.distance_to(global_position) * 0.25
		if far < NEAREST:
			score -= 8.0
		if gap < NEAREST and far < gap:
			score -= 10.0
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * eye_height, senses.last_known + Vector3.UP * 1.3, Layers.WORLD)
		if space.intersect_ray(ray):
			score -= 9.0
		for other: Node3D in get_tree().get_nodes_in_group(&"enemy"):
			if other != self and other is Spitter and at.distance_to(other.global_position) < 4.0:
				score -= 4.0
		if score > top:
			top = score
			best = at
	return best

func _strike(a: Attack) -> void:
	if a != _spit:
		super(a)
		return
	if _struck.has(self):
		return
	_struck[self] = true
	if not senses.target:
		return
	var from := mouth()
	var to := senses.target.global_position + Vector3.UP * 0.3 if senses.visible else senses.last_known
	var time := clampf(from.distance_to(to) / 17.0, 0.45, 1.5)
	# From outside the player's view it does not lead: anyone on the move is missed.
	if senses.target is CharacterBody3D and not _out_of_view():
		to += (senses.target as CharacterBody3D).velocity * Vector3(1, 0, 1) * time * _tune(&"lead") * 0.85
	var off := lerpf(1.6, 0.3, _tune(&"lead"))
	to += Vector3(randf_range(-off, off), 0, randf_range(-off, off))
	Spit.lob(from, to, self, 17.0).damage = _spit.damage
	Sfx.play(&"spitter_spit", from, 2.0)
	Fx.burst(&"acid", from, forward(), 0.5)

func _finish_attack(a: Attack) -> void:
	super(a)
	if a != _spit:
		return
	_volley -= 1
	if _volley > 0 and senses.visible and not _out_of_view():
		_attack = _spit
		_attack_time = _windup(_spit) * 0.45
		_struck.clear()
		_to(State.ATTACK)
		return
	_cooldowns[&"spit"] = _tune(&"spit_cooldown") * randf_range(0.8, 1.25)

func _out_of_view() -> bool:
	var player := senses.target as Player
	return player and player.view.forward().dot(player.view.global_position.direction_to(global_position)) < 0.5

func mouth() -> Vector3:
	return model.bone_position("muzzle_bone")

func _dying(hit: Hit) -> void:
	# The sac goes up a beat later: long enough to see it coming.
	var part := hit.part
	# By then whoever did it may be gone.
	var by_player := is_instance_valid(hit.source) and hit.source is Player
	await get_tree().create_timer(0.12 if hit.weak else 0.5, false).timeout
	if not is_inside_tree() or (part == &"head" and randf() < 0.4):
		return
	var at := model.bone_position("sac")
	Fx.explosion(at, 3.4, 42.0 * (Tuning.value(&"enemy_damage") if not by_player else 1.0), hit.source if is_instance_valid(hit.source) else null, &"blast", true)
	AcidPool.spill(get_parent(), at, 2.2, 7.0)
	Fx.gibs(at, Vector3.UP, 8, false, 6.0)
	model.skin_mesh(model.info.sac_mesh).hide()
