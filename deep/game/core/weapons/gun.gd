class_name Gun extends Node
# Hitscan guns: one accurate rivet or a fan of pellets.

var arsenal: Arsenal
var _rng := RandomNumberGenerator.new()

func setup(owner_arsenal: Arsenal) -> void:
	arsenal = owner_arsenal

func fire(rounds: int) -> void:
	var player := arsenal.player
	var data := arsenal.data
	var eye := player.view.aim_origin()
	var aim := player.view.forward()
	aim = AimAssist.shot(player, eye, aim, data)
	var muzzle := arsenal.hands.muzzle_position()
	var heaviest := 0.0
	var pellets := data.pellets * rounds
	for i in pellets:
		var dir := _scatter(aim, arsenal.spread(), i, pellets)
		heaviest = maxf(heaviest, _trace(eye, dir, data, muzzle, i))
	_feel(data, muzzle, rounds)
	Game.make_noise(player.global_position, data.noise, player)
	if data.hit_stop > 0.0 and heaviest > 0.0:
		Fx.hit_stop(data.hit_stop)

func _scatter(aim: Vector3, degrees: float, index: int, count: int) -> Vector3:
	var angle := _rng.randf() * TAU
	var away := sqrt(_rng.randf())
	if count > 1:
		# Pellets fill the cone evenly, so close shots are dependable.
		angle = index * 2.39996 + _rng.randf_range(-0.3, 0.3)
		away = sqrt((index + 0.5) / count) * _rng.randf_range(0.85, 1.1)
	var off := tan(deg_to_rad(degrees)) * away
	var basis := Fx._facing(aim)
	return (aim + basis.x * cos(angle) * off + basis.y * sin(angle) * off).normalized()

## Follow one round through whatever it hits. Returns damage done to living things.
func _trace(eye: Vector3, dir: Vector3, data: WeaponData, muzzle: Vector3, index: int) -> float:
	var space := arsenal.player.get_world_3d().direct_space_state
	var skip: Array[RID] = [arsenal.player.get_rid()]
	var left := data.pierce
	var done := 0.0
	var end := eye + dir * data.reach
	var struck: Array[Node] = []
	for hop in 10:
		var ray := PhysicsRayQueryParameters3D.create(eye, eye + dir * data.reach, Layers.SHOOTABLE, skip)
		ray.collide_with_areas = true
		var found := space.intersect_ray(ray)
		if not found:
			break
		end = found.position
		var thing: Node = found.collider
		skip.append(found.rid)
		if thing is Area3D and not thing.has_method("take_hit"):
			continue
		var hurt := thing if thing.has_method("take_hit") else null
		if hurt is Hitbox:
			hurt = _soft_spot(space, hurt, found.position, dir)
			thing = hurt
		if hurt:
			var owner_: Node = (thing as Hitbox).owner_body if thing is Hitbox else thing
			if owner_ in struck or (owner_ is Enemy and not owner_.hostile_to_player()):
				continue  # a friend in the way does not shield what is behind
			struck.append(owner_)
			var damage := data.damage_at(eye.distance_to(end)) * Tuning.value(&"player_damage")
			var hit := Hit.make(damage, data.hit_kind, arsenal.player, end, dir, data.force)
			hit.stagger = data.stagger
			hit.effects = arsenal._effects[data.id]
			hurt.take_hit(hit)
			done += damage
			if thing is Hitbox and left > 0:
				left -= 1
				continue
		if not thing is Hitbox and index % 2 == 0:
			Fx.impact(Surfaces.of(thing), end, found.normal, 1.0 if data.pellets == 1 else 0.75)
		break
	if index % 2 == 0:
		Fx.cross_water(eye, end, 1.0 if data.pellets == 1 else 0.75)
	Fx.tracer(muzzle, end, data.flash_color, 260.0, 0.02 if data.pellets == 1 else 0.012)
	return done

func _feel(data: WeaponData, muzzle: Vector3, rounds: int) -> void:
	var view := arsenal.player.view
	var steady := lerpf(1.0, 0.7, arsenal.aim_amount)
	view.kick(data.recoil * steady * rounds, _rng.randf_range(-1, 1) * data.recoil_side * steady)
	view.add_trauma(data.shake * rounds)
	Settings.rumble(data.rumble_weak, data.rumble_strong, data.rumble_time)
	arsenal.hands.fire(data)
	Fx.flash(muzzle, data.flash_color, data.flash_energy * rounds, 7.0 + data.flash_energy, 0.07)
	Fx.burst(&"muzzle_smoke", muzzle, view.forward(), 1.0 if data.pellets == 1 else 2.2)
	if data.casing and data.casing_on_shot:
		arsenal.eject(data.casing)
	if data.pellets > 1:
		Fx.burst(&"powder", muzzle, view.forward(), 0.8)
	Sfx.play(StringName(String(data.id).trim_suffix("_gun") + "_fire"), null, 0.0)

## Hitboxes are a little larger than the body. A shot that would pass through the edge of an
## arm into the weak point just behind it counts as what the player aimed at.
func _soft_spot(space: PhysicsDirectSpaceState3D, first: Hitbox, at: Vector3, dir: Vector3) -> Hitbox:
	var best := first
	if first.part == &"armour":
		return first
	var skip: Array[RID] = [first.get_rid()]
	for i in 3:
		var ray := PhysicsRayQueryParameters3D.create(at, at + dir * 0.4, Layers.HITBOX, skip)
		ray.collide_with_areas = true
		ray.collide_with_bodies = false
		var found := space.intersect_ray(ray)
		if not found:
			break
		skip.append(found.rid)
		var next := found.collider as Hitbox
		# Never through to the far side: a chest shot is no hit on what clings to the back.
		if next and next.owner_body == first.owner_body and next.multiplier > best.multiplier \
				and dir.dot(next.global_position - first.owner_body.global_position) < 0.08:
			best = next
	return best
