class_name CoopFoes extends Node
# Enemies think on the host only. The guest has the same creatures with their minds switched off:
# they go where the host's went, play what the host's played, and hand every hit to the host.
# Spit, shock waves, acid, flares and what is dropped to be picked up are copied as they are made.

## The one behind the grating, which means no harm to whoever is watching. It has no scene of its own.
const SHOWN := "show_warden"
const PER_SECOND := 20
const CHUNK := 40
const STRIDE := 9

const ALIVE := 1
const DORMANT := 2
const WET := 4
const FIGHTING := 8
const HIDDEN := 16
const OPEN := 32
const STAGGERED := 64
const CHARGING := 128
const ATTACKING := 256
const ASLEEP := 512

var _ids := {}
var _foes := {}
var _tracks := {}
var _speeds := {}
var _watched := {}
## Host: the last word about each, and how often it has been said.
var _said := {}
var _same := {}
## Not yet shown where it is.
var _new := {}
## Known of, but not yet reported on.
var _fresh := {}
var _followed := 0.0
var _shots := {}
var _next := 1
var _tick := 0
var _pace := CoopPace.new(1.0 / PER_SECOND)
var _making := false
var _boss := 0

func _ready() -> void:
	get_tree().node_added.connect(_on_node)
	Game.boss_changed.connect(_on_boss)

func id_of(node: Variant) -> int:
	return _ids.get(node.get_instance_id(), 0) if is_instance_valid(node) and node is Node else 0

func foe(id: int) -> Node:
	var node: Variant = _foes.get(id, _shots.get(id))
	return node if is_instance_valid(node) and node.is_inside_tree() else null

func count() -> int:
	return _foes.values().filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive).size()

## Which are alive: number -> kind, and the place of those that the level came with.
func roll() -> Dictionary:
	var out := {}
	for id: int in _foes:
		if is_instance_valid(_foes[id]) and _foes[id].alive:
			out[id] = [String(_foes[id].id), CoopWorld.path_of(_foes[id]) if _foes[id].owner else ""]
	return out

func enter(level: Level) -> void:
	_ids.clear()
	_foes.clear()
	_tracks.clear()
	_speeds.clear()
	_watched.clear()
	_new.clear()
	_fresh.clear()
	_said.clear()
	_same.clear()
	_shots.clear()
	_next = 1
	_boss = 0
	_pace = CoopPace.new(1.0 / PER_SECOND)
	for e in _all(level):
		if Coop.guest:
			_quieten(e)
		else:
			_enlist(e)

## Not by group: a level may keep some asleep, out of every group, until their fight. See _asleep().
func _all(level: Node) -> Array[Node]:
	return level.find_children("*", "Enemy", true, false)

func _asleep(e: Enemy) -> bool:
	return not e.is_in_group(&"enemy")

# ---- the host ----------------------------------------------------------

func _on_node(node: Node) -> void:
	if not Coop.active or not is_instance_valid(Game.level):
		return
	if node is Flare:
		if Coop.mine(node.thrower):
			_flare.call_deferred(node)
	elif Coop.guest:
		# Those the level came with have an owner, and wait for the host's word.
		if node is Enemy and not _making and not node.owner:
			_stray.call_deferred(node)
	elif node is Enemy:
		if Coop.tale._here_now:
			_enlist.call_deferred(node)
	elif node is Spit or node is ShockRing or node is AcidPool or node is Pickup and node.dropped:
		_made.call_deferred(node)

func _enlist(e: Variant) -> void:
	if not is_instance_valid(e) or not e.is_inside_tree() or id_of(e):
		return
	var id := _next
	_next += 1
	_ids[e.get_instance_id()] = id
	_foes[id] = e
	if e is Boss and Coop.link.other and e.health == e.max_health:
		e.max_health *= CoopScaling.BOSS_HEALTH
		e.health = e.max_health
	e.model.did.connect(_on_did.bind(id))
	e.died.connect(_on_died.bind(id))
	e.tree_exited.connect(_on_gone.bind(id))
	if Coop.together():
		_announce(id)

func _announce(id: int) -> void:
	var e := foe(id) as Enemy
	if e and e.alive:
		# One that the level came with is known by its place, any other by its kind.
		var path := CoopWorld.path_of(e) if e.owner else ""
		_born.rpc_id(Coop.link.other, Coop.tale.epoch, Coop.link.stamp(), id, path, SHOWN if e is ShowWarden else String(e.id), e.global_transform, e.dormant, e.lost.keys(), e.max_health, e.model.look_name(), e.model.wounds.snapshot() if e.model.wounds else [])
		_watched.erase(id)
		if e.model._spin:
			_on_did(&"spin", [e.model._spin.rate], id)
		# A scene has some up and in a pose of its own that still count as asleep
		if e.dormant and not e._lying and not e.model._frozen:
			_on_did(&"freeze", [false], id)
		if e.model.held() and not e._lying:
			_on_did(&"hold", [e.model.held()], id)

func greet() -> void:
	for id: int in _foes:
		_announce(id)
	_known.rpc_id(Coop.link.other, Coop.tale.epoch, _foes.keys())
	for p: Pickup in Game.level.find_children("*", "Pickup", true, false):
		if p.dropped and not p.is_queued_for_deletion():
			_lies(p)
	_boss = 0
	_on_boss(Game.boss)

func _on_did(what: StringName, args: Array, id: int) -> void:
	if Coop.together() and foe(id):
		_does.rpc_id(Coop.link.other, Coop.tale.epoch, id, what, args)

func _on_died(_e: Enemy, id: int) -> void:
	if Coop.together():
		_died.rpc_id(Coop.link.other, Coop.tale.epoch, id)

func _on_gone(id: int) -> void:
	var e: Variant = _foes.get(id)
	# Moved to another parent is not gone.
	if is_instance_valid(e) and not e.is_queued_for_deletion():
		return
	_foes.erase(id)
	_watched.erase(id)
	if Coop.together() and Coop.host:
		_gone.rpc_id(Coop.link.other, Coop.tale.epoch, id)

func _on_boss(boss: Node) -> void:
	if Coop.host and Coop.together() and id_of(boss) != _boss:
		_boss = id_of(boss)
		_boss_is.rpc_id(Coop.link.other, Coop.tale.epoch, _boss)

func _made(node: Variant) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or not Coop.together():
		return
	if node is Spit:
		_spit.rpc_id(Coop.link.other, Coop.tale.epoch, _number(node), id_of(node.thrower), node.global_position, node.velocity, node.mark, node.kind)
	elif node is ShockRing:
		_ring.rpc_id(Coop.link.other, Coop.tale.epoch, id_of(node.owner_body), node.global_position, node.reach, node.speed)
	elif node is AcidPool:
		_pool.rpc_id(Coop.link.other, Coop.tale.epoch, node.global_position, node.radius, node.life)
	elif node is Pickup:
		_lies(node)

## For something that is there only for a while: the guest's goes when this one does.
func _number(node: Node) -> int:
	if id_of(node):
		return id_of(node)
	var id := _next
	_next += 1
	_shots[id] = node
	_ids[node.get_instance_id()] = id
	node.tree_exited.connect(func() -> void:
		_shots.erase(id)
		if Coop.together():
			_popped.rpc_id(Coop.link.other, Coop.tale.epoch, id))
	return id

func _lies(p: Pickup) -> void:
	_lying.rpc_id(Coop.link.other, Coop.tale.epoch, _number(p), StringName(p.kind), p.item, p.title, p.left if p.left > 0 else p.amount, p.lands if p.lands != Vector3.INF else p.global_position)

func _physics_process(delta: float) -> void:
	_tick += 1
	if not Coop.together():
		return
	if Coop.guest:
		_follow(delta)
	elif _tick % (60 / PER_SECOND) == 0:
		_send()

func _send() -> void:
	var now := Coop.link.stamp()
	var out := PackedFloat32Array()
	for id: int in _foes:
		var e := foe(id) as Enemy
		if not e:
			continue
		# Send changes only. Do not pack extra flags into the float carrying health.
		var target := e.senses.target
		var watching := Coop.number(target) if target is Player else -1
		if watching != _watched.get(id, -1):
			_watched[id] = watching
			_on_did(&"watch", [watching], id)
		var turn := e.global_basis.get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		var flags := int(e.alive) * ALIVE | int(e.dormant) * DORMANT | int(e.is_wet()) * WET | int(e._fighting) * FIGHTING \
			| int(not e.model.visible or not _zone_shown(e)) * HIDDEN | int(e.state == Enemy.State.STAGGER) * STAGGERED | int(e.is_charging()) * CHARGING \
			| int(e.state == Enemy.State.ATTACK) * ATTACKING | int(_asleep(e)) * ASLEEP
		if e is Boss and e.open > 0.0 or e is Charger and e.dazed > 0.0:
			flags |= OPEN
		var at := e.global_position
		var speed := Vector2(e.velocity.x, e.velocity.z).length()
		# Health in 0..1 and the flags share a float: whole part and fraction.
		var now_is := [id, at.x, at.y, at.z, turn.x, turn.y, turn.z, speed, flags + clampf(e.health / maxf(e.max_health, 1.0), 0.0, 1.0) * 0.99]
		# Nothing new is said twice more, should the last word be lost, and then once a second.
		_same[id] = _same.get(id, 0) + 1 if now_is == _said.get(id) else 0
		_said[id] = now_is
		if _same[id] > 2 and (_tick / 3 + id) % 20 != 0:
			continue
		out.append_array(now_is)
		if out.size() >= CHUNK * STRIDE:
			_are.rpc_id(Coop.link.other, Coop.tale.epoch, now, out)
			out = PackedFloat32Array()
	if out:
		_are.rpc_id(Coop.link.other, Coop.tale.epoch, now, out)

func _zone_shown(e: Enemy) -> bool:
	var zone := e.get_parent() as EncounterZone
	return not zone or zone.visible

# ---- the guest ---------------------------------------------------------

func _quieten(e: Enemy) -> void:
	e.set_physics_process(false)
	e.senses.close()
	e.agent.avoidance_enabled = false

## A level script on the guest made an enemy of its own. Only the host's are real.
func _stray(e: Variant) -> void:
	if is_instance_valid(e) and not id_of(e) and Coop.tale._here_now:
		e.queue_free()

@rpc("authority", "call_remote", "reliable")
func _born(at: int, sent: float, id: int, path: String, kind: String, place: Transform3D, dormant: bool, lost: Array, max_health: float, look: String, wounds: Array) -> void:
	if not Coop.tale.here(at) or _foes.has(id):
		return
	var e := CoopWorld.node_at(path) as Enemy if path else null
	if not e:
		var scene := "res://enemies/%s.tscn" % kind
		if kind != SHOWN and (not kind.is_valid_identifier() or not ResourceLoader.exists(scene)):
			return
		_making = true
		e = ShowWarden.new() if kind == SHOWN else (load(scene) as PackedScene).instantiate()
		e.dormant = dormant
		e.model.look = EnemyModel.Looks.named(e.id, look)
		Game.level.add_child(e)
		_making = false
		_quieten(e)
	else:
		e.model.receive_look(look)
	e.global_transform = place
	e.reset_physics_interpolation()
	e.max_health = max_health
	e.health = max_health
	if e.dormant and not dormant:
		_wake(e)
		e.model.release()
		e.model.freeze(false)
	for mark: Array in wounds:
		e.model.wounds.add_mark(mark[0], mark[1])
	for part: StringName in lost:
		e.lost[part] = true
		e.model.detach(part, Vector3.UP)
	_ids[e.get_instance_id()] = id
	_foes[id] = e
	_tracks[id] = CoopTrack.new()
	_tracks[id].add(sent, place.origin, place.basis.get_rotation_quaternion())
	_new[id] = true
	_fresh[id] = true
	_speeds[id] = 0.0

## All that are left. Anything else the level came with has been dealt with already.
@rpc("authority", "call_remote", "reliable")
func _known(at: int, ids: Array) -> void:
	if not Coop.tale.here(at):
		return
	for e in _all(Game.level):
		if id_of(e) not in ids:
			e.queue_free()

@rpc("authority", "call_remote", "unreliable", 1)
func _are(at: int, sent: float, all: PackedFloat32Array) -> void:
	if not Coop.tale.here(at):
		return
	_pace.note(sent)
	for i in range(0, all.size() - STRIDE + 1, STRIDE):
		var id := int(all[i])
		var e := foe(id) as Enemy
		if not e:
			continue
		var w := sqrt(maxf(1.0 - all[i + 4] ** 2 - all[i + 5] ** 2 - all[i + 6] ** 2, 0.0))
		# News of it was held up. It is where it is by now, and did not dash there.
		if _fresh.erase(id) and sent - _tracks[id].last().time > CoopTrack.SILENCE:
			_tracks[id].clear()
			_new[id] = true
		_tracks[id].add(sent, Vector3(all[i + 1], all[i + 2], all[i + 3]), Quaternion(all[i + 4], all[i + 5], all[i + 6], w).normalized())
		_speeds[id] = all[i + 7]
		var flags := int(all[i + 8])
		# Also of the dead: what was blown to bits is hidden, and gone a moment later.
		e.model.visible = flags & HIDDEN == 0
		if not e.alive:
			continue
		e.health = (all[i + 8] - flags) / 0.99 * e.max_health
		if _asleep(e) != (flags & ASLEEP != 0):
			_rouse(e, flags & ASLEEP == 0)
		if flags & DORMANT:
			e.dormant = true
		else:
			_wake(e)
		e.wet = int(flags & WET != 0)
		e._set_fighting(flags & FIGHTING != 0)
		e.state = Enemy.State.ATTACK if flags & ATTACKING else (Enemy.State.STAGGER if flags & STAGGERED else (Enemy.State.HUNT if flags & FIGHTING else Enemy.State.IDLE))
		if e is Charger:
			e._charging = flags & CHARGING != 0
			e.dazed = float(flags & OPEN != 0)
		if e is Boss:
			e.open = float(flags & OPEN != 0)
			# Each begins with his health held at its mark, which comes a hair rounded.
			e.phase = 1 + e.phase_marks.filter(func(m: float) -> bool: return e.health < (m + 0.001) * e.max_health).size()

func _follow(delta: float) -> void:
	var now := _pace.time(delta)
	# After a hitch the first tick makes up for all the time that was lost.
	var span := maxf(Coop.link.clock() - _followed, delta)
	_followed = Coop.link.clock()
	for id: int in _foes:
		var e := foe(id) as Enemy
		if not e or _tracks[id].empty():
			continue
		var was := e.global_position
		var at: Transform3D = _tracks[id].sample(now)
		e.global_transform = at
		var jumped: bool = _tracks[id].jumped or _new.erase(id)
		e.velocity = Vector3.ZERO if jumped else (at.origin - was) / span
		if jumped:
			e.reset_physics_interpolation()
		# The dead lie as they fell. Moved, they would stand again as soon as their last clip is over.
		if e.alive:
			e.model.move(_speeds[id] if e.state != Enemy.State.STAGGER else 0.0, delta)

@rpc("authority", "call_remote", "reliable")
func _does(at: int, id: int, what: StringName, args: Array) -> void:
	var e := foe(id) as Enemy
	if not e or not Coop.tale.here(at):
		return
	match what:
		&"wound":
			e.model.wounds.add_mark(args)
		&"watch":
			var players := Coop.players()
			e.model.watching = players[args[0]] if args[0] >= 0 and args[0] < players.size() else null
		&"flinch", &"jolt", &"die":
			var hit := Hit.make(args[0], args[1], null, args[2], args[3], args[4])
			hit.part = args[5]
			hit.weak = args[6]
			if what == &"die":
				_end(e)
				e.model.remote_limp = args.size() > 7 and args[7]
			e.model.call(what, hit)
		&"play", &"play_attack", &"hold", &"release", &"freeze", &"tell", &"detach", &"restore", &"sink", &"spin":
			if what == &"detach":
				e.lost[args[0]] = true
			e.model.callv(what, args)

## What the level's own script did on the host, where alone it runs.
func _rouse(e: Enemy, on: bool) -> void:
	for group: StringName in [&"enemy", &"combatant", &"boss"]:
		if not on:
			e.remove_from_group(group)
		elif group != &"boss" or e is Boss:
			e.add_to_group(group)
	if not on:
		return
	e.process_mode = Node.PROCESS_MODE_INHERIT
	var zone := e.get_parent() as EncounterZone
	if zone:
		zone.process_mode = Node.PROCESS_MODE_INHERIT
		zone.visible = true
	for box in e.model.hitboxes:
		if is_instance_valid(box) and box.has_meta(&"layer") and not e.lost.has(box.part):
			box.collision_layer = box.get_meta(&"layer")

## The host says separately how it gets up, so not by way of wake().
func _wake(e: Enemy) -> void:
	if e._lying:
		e._lying = false
		e.collision_layer = e.on_foot()
	e.dormant = false

func _end(e: Enemy) -> void:
	if not e.alive:
		return
	e.alive = false
	e.health = 0.0
	e.state = Enemy.State.DEAD
	e._set_fighting(false)
	e.collision_layer = 0
	e.model.disable_hitboxes()

@rpc("authority", "call_remote", "reliable")
func _died(at: int, id: int) -> void:
	var e := foe(id) as Enemy
	if e and Coop.tale.here(at):
		_end(e)
		e.died.emit(e)

@rpc("authority", "call_remote", "reliable")
func _gone(at: int, id: int) -> void:
	var e := foe(id)
	if e and Coop.tale.here(at):
		e.queue_free()
	if at == Coop.tale.epoch:
		_foes.erase(id)

@rpc("authority", "call_remote", "reliable")
func _boss_is(at: int, id: int) -> void:
	if Coop.tale.here(at):
		Game.boss = foe(id)

# ---- things thrown -----------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _spit(at: int, id: int, from: int, place: Vector3, velocity: Vector3, mark: Vector3, kind: StringName) -> void:
	if not Coop.tale.here(at):
		return
	var s := CoopSpit.new()
	s.thrower = foe(from) as Enemy
	s.velocity = velocity
	s.mark = mark
	s.kind = kind
	_ids[s.get_instance_id()] = id
	_shots[id] = s
	Game.level.add_child(s)
	s.global_position = place
	s.reset_physics_interpolation()

@rpc("authority", "call_remote", "reliable")
func _popped(at: int, id: int) -> void:
	if Coop.tale.here(at) and foe(id):
		foe(id).queue_free()
	_shots.erase(id)

@rpc("authority", "call_remote", "reliable")
func _ring(at: int, who: int, place: Vector3, reach: float, speed: float) -> void:
	var e := foe(who) as Enemy
	if e and Coop.tale.here(at):
		# What it does to anybody is the host's affair.
		ShockRing.strike(e, place, 0.0, reach, speed)

@rpc("authority", "call_remote", "reliable")
func _pool(at: int, place: Vector3, radius: float, life: float) -> void:
	if Coop.tale.here(at):
		var pool := AcidPool.new()
		pool.radius = radius
		pool.life = life
		Game.level.add_child(pool)
		pool.global_position = place

## Only to be seen: whoever walks over it, the host hands it out.
@rpc("authority", "call_remote", "reliable")
func _lying(at: int, id: int, kind: StringName, item: StringName, title: String, amount: int, place: Vector3) -> void:
	if not Coop.tale.here(at) or foe(id):
		return
	var p := Pickup.new()
	p.kind = kind
	p.item = item
	p.title = title
	p.amount = amount
	p.dropped = true
	p.name = "Dropped%d" % id
	_ids[p.get_instance_id()] = id
	_shots[id] = p
	Game.level.add_child(p)
	# Not before: coming into the tree would switch it on again
	p.set_physics_process(false)
	p.global_position = place
	p.reset_physics_interpolation()

func _flare(node: Variant) -> void:
	if is_instance_valid(node) and node.is_inside_tree():
		Coop.people.do(&"flare", [node.global_position, node.linear_velocity])
