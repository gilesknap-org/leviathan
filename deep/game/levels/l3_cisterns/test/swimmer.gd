extends "res://levels/l1_station/test/walk_stage.gd".Walker
# The bot for the Cisterns. It swims, lets a pale one go by, and if it must fight one does it as a careful person would:
# legs from the front, anything when it is dazed, aside when the charge comes, the stone between them to reload.

const STONE := Vector3(-24.4, 19.1, -17.4)

## Picks the fight with a pale one instead of waiting for it to pass.
var bold := false
var waiting := false
## Seconds for which it turns its back on every fight.
var leaving := 0.0

var _keenness := 0.0
var _roar := {}
var _aside_to := Vector3.ZERO

func setup(who: Player, skill_: StringName, seed_ := 0) -> void:
	super(who, skill_, seed_)
	_p = _p.duplicate()
	_keenness = _p.weak

func _physics_process(delta: float) -> void:
	_p.weak = 1.0 if _pale() else _keenness
	waiting = false
	super(delta)

func _choose(delta: float) -> void:
	super(delta)
	leaving -= delta
	if leaving > 0.0:
		_target = null

func _pale() -> Warden:
	return _target as Warden if is_instance_valid(_target) and _target is Warden else null

## Afloat, the way still runs along the bed below: judge it from above.
func _way() -> Vector3:
	while _path.size() > 1 and ((_path[0] - player.global_position) * Vector3(1, 0, 1)).length() < 0.9 and absf(_path[0].y - player.global_position.y) < 4.0:
		_path.remove_at(0)
	# Comes up for air, and out at the bank
	var swim: CisternSwim = Game.level.find_children("*", "CisternSwim", true, false)[0]
	if swim.under:
		tap("jump", 0.25)
	var on := super()
	var w := _in_the_way()
	if not w or bold:
		return on
	waiting = true
	_anchor = Vector3.INF
	var away := (player.global_position - w.global_position) * Vector3(1, 0, 1)
	return away if away.length() < 8.0 else Vector3.ZERO

## A pale one minding its own business on the next stretch.
func _in_the_way() -> Warden:
	for e: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not e is Warden or not e.alive or e.is_hunting() or e.global_position.distance_to(player.global_position) > 15.0:
			continue
		var run := 0.0
		var last := player.global_position
		for at in _path:
			run += last.distance_to(at)
			if run > 15.0:
				break
			if Geometry3D.get_closest_point_to_segment(e.global_position, last, at).distance_to(e.global_position) < 5.8:
				return e
			last = at
	return null

## A pale one that minds its own business is left to it, as the rules of the house say. So is a far shape in the nave.
func _look_around(delta: float) -> void:
	super(delta)
	for e: Variant in _known.keys():
		if is_instance_valid(e) and not e.is_hunting() and (e.id == &"warden" and not (bold and e.get_parent().name == &"Ribs")
				or e.id == &"stalker" and e.global_position.distance_to(player.global_position) > 16.0):
			_known.erase(e)

func _weak_spot() -> Node3D:
	var w := _pale()
	if not w or w.dazed > 0.0 or not _faces(w):
		return super()
	var best: Node3D
	var eye := player.view.aim_origin()
	for box in w.model.hitboxes:
		if is_instance_valid(box) and box.collision_layer != 0 and box.part in [&"leg_l", &"leg_r"] \
				and (not best or eye.distance_to(box.global_position) < eye.distance_to(best.global_position)):
			best = box
	return best

func _faces(w: Warden) -> bool:
	return -player.view.forward().dot(w.forward()) > 0.1

func _armoured(e: Enemy) -> bool:
	if e is Warden:
		return (e as Warden).dazed <= 0.0 and _faces(e) and e.global_position.distance_to(player.global_position) > 13.0
	return super(e)

## The roar gives the charge away; the time to jump aside is when it goes, not when it starts.
func _dodge(delta: float) -> void:
	var all := _known
	_known = {}
	for e: Enemy in all:
		if not e is Warden:
			_known[e] = all[e]
	super(delta)
	_known = all
	for e: Enemy in _known:
		var w := e as Warden
		if not w:
			continue
		if w.state != Enemy.State.ATTACK or not w._attack:
			_roar.erase(w)
			continue
		if not _roar.has(w):
			_roar[w] = {at = w._windup(w._attack) * _rng.randf_range(0.78, 1.0), will = _rng.randf() < _p.dodge}
		if _roar[w].will and w._attack_time >= _roar[w].at and player.motor.dash_ready <= 0.0 and player.global_position.distance_to(w.global_position) < 14.0:
			_roar[w].will = false
			tap("dash")

func _avoid_walls(wish: Vector3) -> Vector3:
	var w := _pale()
	if not w or not w.is_hunting():
		return super(wish)
	var here := player.global_position
	if w.is_charging() or w.state == Enemy.State.ATTACK and w._attack == w.charge:
		if _aside_to == Vector3.ZERO:
			var side := w.forward().cross(Vector3.UP).normalized()
			_aside_to = side if _room(side) > _room(-side) else -side
		return _aside_to * 2.0
	_aside_to = Vector3.ZERO
	var from_stone := (here - STONE) * Vector3(1, 0, 1)
	if (player.arsenal.reloading() or player.health < 45.0) and from_stone.length() < 12.0 and w.dazed <= 0.0:
		var behind := STONE + ((STONE - w.global_position) * Vector3(1, 0, 1)).normalized() * 2.0
		return super((behind - here) * Vector3(1, 0, 1))
	return super(wish)

func _room(dir: Vector3) -> float:
	var from := player.global_position + Vector3.UP * 0.6
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 5.0, Layers.WORLD))
	return from.distance_to(hit.position) if hit else 5.0
