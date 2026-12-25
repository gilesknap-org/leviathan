class_name Spanner extends Node
# The melee swing: a short arc that lands a moment after the button.

const CONTACT := 0.16
const ARC := 0.62

var arsenal: Arsenal
var _time := -1.0

func setup(owner_arsenal: Arsenal) -> void:
	arsenal = owner_arsenal

func swing() -> void:
	_time = 0.0
	arsenal.hands.play_on(&"spanner", &"fire", arsenal.info(&"spanner").interval)
	Sfx.play(&"spanner_swing")
	_heave(0.5, -0.45)

func tick(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	if _time >= CONTACT:
		_time = -1.0
		_land()

func _land() -> void:
	var player := arsenal.player
	var data := arsenal.info(&"spanner")
	var eye := player.view.aim_origin()
	var ahead := player.view.forward()
	var space := player.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = data.reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, eye)
	query.collision_mask = Layers.HITBOX
	query.collide_with_areas = true
	query.collide_with_bodies = false
	# The best hitbox of each body: nearest to where you are looking.
	var best := {}
	for found in space.intersect_shape(query, 32):
		var box := found.collider as Hitbox
		if not box:
			continue
		var to := box.global_position - eye
		var facing := ahead.dot(to.normalized())
		if facing < ARC and to.length() > 0.9:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, box.global_position, Layers.WORLD)
		if space.intersect_ray(ray):
			continue
		if not best.has(box.owner_body) or best[box.owner_body][1] < facing:
			best[box.owner_body] = [box, facing]
	var targets := best.values()
	targets.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var landed := false
	for pair: Array in targets.slice(0, 1 + data.pierce):
		var box: Hitbox = pair[0]
		var hit := Hit.make(data.damage * Tuning.value(&"player_damage"), data.hit_kind, player, _skin(eye, box, space), ahead, data.force)
		hit.stagger = data.stagger
		hit.effects = arsenal._effects[&"spanner"]
		box.take_hit(hit)
		landed = true
	if not landed:
		landed = _strike_world(eye, ahead, data, space)
	Game.make_noise(player.global_position, data.noise if landed else 3.0, player)
	# The head goes with the arm, down and to the left, and further when something stops it.
	_heave(-1.9 if landed else -0.9, 1.5 if landed else 0.8)
	if landed:
		Settings.rumble(data.rumble_weak, data.rumble_strong, data.rumble_time)
		player.view.add_trauma(data.shake)
		if targets:
			Fx.hit_stop(data.hit_stop)

## Where the blow meets the body, so that the blood starts on the outside of it.
func _skin(eye: Vector3, box: Hitbox, space: PhysicsDirectSpaceState3D) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(eye, box.global_position, Layers.HITBOX)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var found := space.intersect_ray(query)
	return found.position if found else box.global_position

func _heave(up: float, side: float) -> void:
	if not Settings.on(&"reduce_motion"):
		var share := Settings.num(&"shake")
		arsenal.player.view.kick(up * share, side * share)

func _strike_world(eye: Vector3, ahead: Vector3, data: WeaponData, space: PhysicsDirectSpaceState3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + ahead * data.reach, Layers.WORLD)
	var found := space.intersect_ray(ray)
	if not found:
		return false
	var hit := Hit.make(data.damage, data.hit_kind, arsenal.player, found.position, ahead, data.force)
	if found.collider.has_method("take_hit"):
		found.collider.take_hit(hit)
	var kind := Surfaces.of(found.collider)
	Fx.burst({&"metal": &"sparks", &"grate": &"sparks", &"wood": &"splinters", &"grass": &"blades", &"dirt": &"soil", &"sand": &"sand"}.get(kind, &"chips"), found.position, found.normal)
	Sfx.play(StringName("spanner_hit_" + kind), found.position)
	return true
