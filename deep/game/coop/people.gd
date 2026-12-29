class_name CoopPeople extends Node
# The two players: how each looks on the other's machine, who is hurt, down and helped up, what
# they press, what their shots do, and what they carry.
# Each machine moves and hurts its own player. The host decides what hits do to the world and
# what is found; weapons, upgrades, amber and keys are shared, ammunition and medicine are not.

const PER_SECOND := 30
## Quiet for this long, the partner is left alone by everything.
const QUIET := 2.5
## How far from the other a player who comes in under way stands.
const STEP_ASIDE := 1.2
const DOWN_TIME := 30.0
const HELP_TIME := 3.0
const HELP_REACH := 3.2
const HELPED_HEALTH := 35.0

## The other one, on this machine. Null until they have loaded the level.
var partner: CoopPartner
## Host: what the partner carries.
var theirs := Loadout.new()
## Guest: joined a level already under way, so begins beside the host.
var late := false
## True while a hit the host sent is applied to this machine's player.
var hurting := false
var heard_at := 0.0

var _tick := 0
var _pack := StreamPeerBuffer.new()
var _over := 0.0
var _carried := {}
var _shared := {}
var _wait := 0.0
var _new_here := true

func _me() -> CoopPlayer:
	var level := Game.level as Level
	return level.player as CoopPlayer if level else null

func _ready() -> void:
	Coop.partner_left.connect(_on_left)
	Coop.partner_joined.connect(func() -> void: _new_here = true)
	Game.noise_made.connect(_on_noise)
	Game.flag_changed.connect(func(id: StringName, _value: Variant) -> void:
		if id == CoopTools.HAVE_LINE and is_instance_valid(partner):
			CoopTools.carry(Game.level as Level))

# ---- coming and going --------------------------------------------------

## Host: a level is about to load. Take the partner's things from the save it loads from.
func recall() -> void:
	partner = null
	_over = 0.0
	var saved: Dictionary = Game.level_states.get("coop", {})
	theirs = Loadout.from_dict(saved) if saved else Game.loadout.for_another()
	Meals.share_out()
	_same_finds()
	_keep()

func theirs_saved() -> Dictionary:
	_keep()
	return theirs.to_dict()

func _keep() -> void:
	Game.level_states["coop"] = theirs.to_dict()

func enter(level: Level) -> void:
	partner = null
	_shared = {}
	_carried = {}
	var me := level.player as CoopPlayer
	if not me:
		return
	if not Game.loadout.changed.is_connected(_wake_wait):
		Game.loadout.changed.connect(_wake_wait)
	me.arsenal.fired.connect(func(id: StringName) -> void: do(&"fire", id))
	me.motor.dashed.connect(do.bind(&"dash", null))
	me.motor.jumped.connect(do.bind(&"jump", null))
	me.healed.connect(do.bind(&"inject", null))

## Both are here: stand the other one next to this one.
func arrive(level: Level) -> void:
	_send_away()
	partner = CoopPartner.new()
	partner.name = "Partner"
	partner.position = level.player.position
	level.add_child(partner)
	CoopTools.carry(level)
	# A menu opened while alone had stopped the world. It goes on for the one who has come.
	get_tree().paused = false
	heard_at = Coop.link.clock()
	if Coop.host:
		if _new_here and not Game.level_states.has("coop"):
			theirs = Game.loadout.for_another()
		partner.health_changed.connect(_note_health)
		_new_here = false
		_shared = {}
		_share()

func _send_away() -> void:
	if not is_instance_valid(partner):
		return
	for foe in get_tree().get_nodes_in_group(&"enemy"):
		if foe is Enemy and foe.senses.target == partner:
			foe.senses.target = null
	partner.queue_free()
	partner = null

func _on_left() -> void:
	_send_away()
	var me := _me()
	if me and me.down and Coop.host:
		me.give_up()

## Where somebody who comes in under way is to stand: a step to one side of the last firm floor under this player.
func spot_for_partner() -> Transform3D:
	var me := _me()
	if not me:
		return Transform3D.IDENTITY
	# The last firm floor of somebody on the lift is the one it left from
	var at := me.global_position if me.safe == Vector3.ZERO or me.riding(0.0) is WorkingsLift else me.safe
	return beside(me.get_world_3d().direct_space_state, Transform3D(Basis(Vector3.UP, me.view.yaw), at))

## The first of right, left, behind and in front with room to stand and floor all the way; else the same spot.
static func beside(space: PhysicsDirectSpaceState3D, at: Transform3D) -> Transform3D:
	var body := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = PlayerMotor.RADIUS
	shape.height = PlayerMotor.STAND_HEIGHT
	body.shape = shape
	body.collision_mask = Layers.WORLD
	body.transform.origin = at.origin + Vector3.UP * (shape.height * 0.5 + 0.2)
	for way: Vector3 in [at.basis.x, -at.basis.x, at.basis.z, -at.basis.z]:
		body.motion = way * STEP_ASIDE
		if space.intersect_shape(body, 1) or space.cast_motion(body)[0] < 1.0:
			continue
		var floor_ := {}
		for part: float in [0.35, 0.7, 1.0]:
			var over := at.origin + body.motion * part
			floor_ = space.intersect_ray(PhysicsRayQueryParameters3D.create(over + Vector3.UP * 0.4, over + Vector3.DOWN * 0.4, Layers.WORLD))
			if not floor_ or floor_.normal.y < 0.8:
				floor_ = {}
				break
		if floor_:
			return Transform3D(at.basis, floor_.position)
	return at

func present() -> bool:
	return is_instance_valid(partner) and Coop.link.clock() - heard_at < QUIET

# ---- where they are ----------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick += 1
	var me := _me()
	if not me or not is_instance_valid(partner) or not Coop.link.other:
		return
	if _tick % (60 / PER_SECOND) == 0:
		_send(me)
	partner.follow(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.3
		if Coop.guest:
			_report()
		else:
			_share()
	if Coop.host:
		_watch_down(me, delta)

func _send(me: CoopPlayer) -> void:
	var ride := Coop.world.mover_id(me.riding(1.0 / PER_SECOND))
	var at := me.global_position
	if ride >= 0:
		at = Coop.world.mover(ride).global_transform.affine_inverse() * at
	var arsenal := me.arsenal
	var flags := 0
	var bits := [me.motor.crouched, me.motor.sprinting, me.motor.on_ground, me.view.lamp_on, arsenal.aiming, arsenal.reloading(), me.down,
		arsenal.beam.active, arsenal.grapple.phase != Grapple.Phase.IDLE, me.in_menu, me.controlled, arsenal.spanner._time >= 0.0]
	for i in bits.size():
		flags |= int(bits[i]) << i
	_pack.clear()
	_pack.put_double(Coop.link.stamp())
	_pack.put_u16(Coop.tale.epoch & 0xffff)
	_pack.put_16(ride)
	for value: float in [at.x, at.y, at.z, me.view.yaw]:
		_pack.put_float(value)
	for value: float in [me.velocity.x, me.velocity.y, me.velocity.z, me.view.pitch, me.motor.eye]:
		_pack.put_float(value)
	_pack.put_u16(flags)
	_pack.put_u8(clampi(ceili(me.health), 0, 255))
	# Right down where nobody fights (Holster, the Garden, a quiet puzzle): empty hands for the other one too
	_pack.put_u8(WeaponData.ALL.find(arsenal.current) + 1 if arsenal.hands._lower < 0.99 else 0)
	_pack.put_u8(me.motor.mode)
	var head: Vector3 = arsenal.grapple._head if flags & CoopPartner.HOOK else Vector3.ZERO
	for value: float in [head.x, head.y, head.z]:
		_pack.put_float(value)
	_stand.rpc_id(Coop.link.other, _pack.data_array)

@rpc("any_peer", "call_remote", "unreliable", 1)
func _stand(bytes: PackedByteArray) -> void:
	if not Coop.link.heard() or bytes.size() != 65 or not is_instance_valid(partner):
		return
	var p := StreamPeerBuffer.new()
	p.data_array = bytes
	var sent := p.get_double()
	if p.get_u16() != Coop.tale.epoch & 0xffff:
		return
	var ride := p.get_16()
	var n: PackedFloat32Array = []
	for i in 9:
		n.append(p.get_float())
	var flags := p.get_u16()
	var health := p.get_u8()
	var weapon := p.get_u8()
	var mode := p.get_u8()
	var head := Vector3(p.get_float(), p.get_float(), p.get_float())
	for value in n:
		if not is_finite(value) or absf(value) > 20000.0:
			return
	if not is_finite(sent) or absf(sent - Coop.link.clock()) > 5.0 or not head.is_finite():
		return
	var now := Coop.link.clock()
	heard_at = now
	partner.heard(sent, Coop.world.mover(ride), Vector3(n[0], n[1], n[2]), n[3], Vector3(n[4], n[5], n[6]).limit_length(60.0),
		clampf(n[7], -1.6, 1.6), clampf(n[8], 0.2, 2.0), flags, health, weapon, mode, head)

## Something to see or hear once: a shot, a dash, a thrown flare.
func do(what: StringName, with: Variant = null) -> void:
	if Coop.together():
		_did.rpc_id(Coop.link.other, Coop.tale.epoch, what, with)

@rpc("any_peer", "call_remote", "reliable")
func _did(at: int, what: StringName, with: Variant) -> void:
	if Coop.link.heard() and Coop.tale.here(at) and is_instance_valid(partner) and Coop.link.allow(&"did", 60) and CoopLink.plain(with):
		partner.act(what, with)

func _on_noise(at: Vector3, radius: float, source: Node) -> void:
	if Coop.guest and Coop.together() and source and source == _me():
		_noise.rpc_id(1, Coop.tale.epoch, at, radius * Game.hearing_scale)

@rpc("any_peer", "call_remote", "reliable")
func _noise(at_epoch: int, at: Vector3, radius: float) -> void:
	if Coop.link.heard() and Coop.host and Coop.tale.here(at_epoch) and present() and Coop.link.allow(&"noise", 40) \
			and at.is_finite() and is_finite(radius) and at.distance_to(partner.global_position) < 15.0:
		Game.make_noise(at, clampf(radius, 0.0, 60.0), partner)

# ---- being hurt --------------------------------------------------------

## Host: the partner was hit here. Their own machine takes it from them.
func hurt(hit: Hit) -> void:
	_hurt.rpc_id(Coop.link.other, Coop.tale.epoch, hit.damage, hit.kind, hit.position, hit.direction, hit.force, Coop.foes.id_of(hit.source))

@rpc("authority", "call_remote", "reliable")
func _hurt(at: int, damage: float, kind: StringName, position: Vector3, direction: Vector3, force: float, from: int) -> void:
	var me := _me()
	if not me or not Coop.tale.here(at):
		return
	hurting = true
	me.take_hit(Hit.make(damage, kind, Coop.foes.foe(from), position, direction, force))
	hurting = false

func top_up(to: float) -> void:
	# The save is written before their machine has answered
	if not partner.down:
		_note_health(maxf(theirs.health, to))
	_top_up.rpc_id(Coop.link.other, Coop.tale.epoch, to)

@rpc("authority", "call_remote", "reliable")
func _top_up(at: int, to: float) -> void:
	if _me() and Coop.tale.here(at):
		_me().top_up(to)

func place(at: Transform3D) -> void:
	_place.rpc_id(Coop.link.other, Coop.tale.epoch, at)

@rpc("authority", "call_remote", "reliable")
func _place(at: int, to: Transform3D) -> void:
	if _me() and Coop.tale.here(at):
		_me().place(to)

# ---- down and up -------------------------------------------------------

## This machine's player has held the button over the other for long enough.
func help() -> void:
	if Coop.guest:
		_help.rpc_id(1, Coop.tale.epoch)
	elif is_instance_valid(partner) and partner.down:
		_get_up.rpc_id(Coop.link.other, Coop.tale.epoch)

@rpc("any_peer", "call_remote", "reliable")
func _help(at: int) -> void:
	var me := _me()
	if Coop.link.heard() and Coop.host and Coop.tale.here(at) and me and me.down and present() and not partner.down \
			and me.down_for > HELP_TIME * 0.8 and partner.global_position.distance_to(me.global_position) < HELP_REACH + 1.5:
		me.get_up()

@rpc("authority", "call_remote", "reliable")
func _get_up(at: int) -> void:
	if _me() and Coop.tale.here(at):
		_me().get_up()

## A scene is starting: nobody watches it from the floor.
func stand_up() -> void:
	var me := _me()
	if me and me.down:
		me.get_up()
	if Coop.host and is_instance_valid(partner) and partner.down and Coop.link.other:
		_get_up.rpc_id(Coop.link.other, Coop.tale.epoch)

## Both down, or one for too long: back to the checkpoint together.
func _watch_down(me: CoopPlayer, delta: float) -> void:
	if (me.down and partner.down) or me.down_for > DOWN_TIME or partner.down_for > DOWN_TIME:
		_over += delta
		if _over > 1.6 and not Game.is_busy():
			_over = -100.0
			Game.retry()
	elif _over > 0.0:
		_over = 0.0

# ---- pressing things ---------------------------------------------------

## Guest: ask the host to use something on this player's behalf.
func use(thing: Node) -> void:
	_use.rpc_id(1, Coop.tale.epoch, CoopWorld.path_of(thing))

@rpc("any_peer", "call_remote", "reliable")
func _use(at: int, path: String) -> void:
	if not Coop.link.heard() or Coop.guest or not Coop.tale.here(at) or not present() or partner.down or not Coop.link.allow(&"use", 20):
		return
	var thing := CoopWorld.node_at(path)
	if not thing or not thing.is_in_group(&"interactable") or thing.is_in_group(&"coop_local") or not thing.can_use(partner):
		return
	var reach: float = PlayerInteract.REACH + (float(thing.get("extra_reach")) if thing.get("extra_reach") else 0.0)
	# A little more than arm's length: they have moved on since.
	if partner.reported().distance_to(thing.use_point()) > reach + 2.5:
		return
	Coop.tale.for_partner = true
	thing.use(partner)
	Coop.tale.for_partner = false

func open_bench() -> void:
	_bench.rpc_id(Coop.link.other, Coop.tale.epoch)

@rpc("authority", "call_remote", "reliable")
func _bench(at: int) -> void:
	if _me() and Coop.tale.here(at):
		(Game.level as Level).hud.open_bench(_me())

# ---- what their shots do -----------------------------------------------

## Guest: this player has hit something the host decides about.
func pass_on(node: Node, hit: Hit, how: StringName) -> void:
	var me := _me()
	# Flares and burning are worked out on the host as well.
	if not me or hit.source != me or hit.kind == &"fire" or not Coop.together():
		return
	var id := Coop.foes.id_of(node)
	_strike.rpc_id(1, Coop.tale.epoch, id, "" if id else CoopWorld.path_of(node), how == &"hooked", hit.damage, hit.kind, hit.position,
		hit.direction, hit.part, hit.stagger)
	# What is certain is shown at once. Armour is not: the host answers for that.
	if node is Enemy and not node is Charger and how == &"hit":
		var foe := node as Enemy
		Coop.echo.hold += 1
		foe._bleed(hit)
		Coop.echo.hold -= 1
		me.report_hit(hit, false)

@rpc("any_peer", "call_remote", "reliable")
func _strike(at: int, id: int, path: String, hook: bool, damage: float, kind: StringName, position: Vector3, direction: Vector3,
		part: StringName, stagger: float) -> void:
	if not Coop.link.heard() or Coop.guest or not Coop.tale.here(at) or not present() or not Coop.link.allow(&"strike", 150):
		return
	if not (is_finite(damage) and is_finite(stagger) and position.is_finite() and direction.is_finite()):
		return
	var node: Node = Coop.foes.foe(id) if id else CoopWorld.node_at(path)
	var data := _weapon(kind, hook)
	if not node or not data or node is Player or not node.has_method(&"take_hit") or (hook and not node.has_method(&"hooked")):
		return
	var far := partner.reported().distance_to(position)
	if far > data.reach + 5.0 or not node is Node3D or (node as Node3D).global_position.distance_to(position) > 12.0:
		return
	var share := 1.0
	if node is Enemy:
		var box := (node as Enemy).model.part_node(part) as Hitbox
		if box:
			share = box.multiplier
		else:
			part = &"body"
	var most := data.damage * Tuning.value(&"player_damage") * share * (0.2 if data.kind == WeaponData.Kind.BEAM else 1.05)
	var hit := Hit.make(clampf(damage, 0.0, most), kind, partner, position, direction.limit_length(1.0), data.force)
	hit.part = part
	hit.weak = share > 1.2
	hit.stagger = clampf(stagger, 0.0, data.stagger + 0.1)
	hit.effects = data.effects(theirs.upgrades.get(data.id, []))
	# They have already seen the blood.
	var seen := node is Enemy and not node is Charger and not hook
	Coop.echo.bloodless = seen
	if hook:
		node.hooked(hit)
	else:
		node.take_hit(hit)
	Coop.echo.bloodless = false

func _weapon(kind: StringName, hook: bool) -> WeaponData:
	for id in WeaponData.ALL:
		if not theirs.has_weapon(id) or (id == &"grapple") != hook or id == &"flare":
			continue
		var data := WeaponData.load_id(id)
		if data.hit_kind == kind:
			return data.upgraded(theirs.upgrades.get(id, []))
	return null

## Host: how a hit of theirs turned out.
func answer(hit: Hit, killed: bool, shown: bool) -> void:
	if killed or not shown:
		_landed.rpc_id(Coop.link.other, Coop.tale.epoch, hit.weak, hit.blocked, killed, shown)

@rpc("authority", "call_remote", "reliable")
func _landed(at: int, weak: bool, blocked: bool, killed: bool, shown: bool) -> void:
	var me := _me()
	if not me or not Coop.tale.here(at):
		return
	var hit := Hit.new()
	hit.weak = weak
	hit.blocked = blocked
	hit.source = me
	if shown:
		me.hit_landed.emit(hit, killed)
	else:
		me.report_hit(hit, killed)

# ---- finding and carrying ----------------------------------------------

func _wake_wait() -> void:
	_wait = minf(_wait, 0.05)

func _finds(of: Loadout) -> Dictionary:
	return {weapons = of.weapons.duplicate(), upgrades = of.upgrades.duplicate(true), amber = of.amber, keys = of.keys.duplicate()}

func _same_finds() -> void:
	for id in Game.loadout.weapons:
		if id not in theirs.weapons:
			theirs.weapons.append(id)
			var data := WeaponData.load_id(id)
			if data.ammo:
				theirs.loaded[id] = data.magazine
				theirs.reserve[data.ammo] = maxi(theirs.reserve.get(data.ammo, 0), data.magazine * 2)
	theirs.upgrades = Game.loadout.upgrades.duplicate(true)
	theirs.amber = Game.loadout.amber
	theirs.keys = Game.loadout.keys.duplicate()

## Host: anything new among the shared finds goes to the partner.
func _share() -> void:
	var now := _finds(Game.loadout)
	if now == _shared:
		return
	_shared = now
	_same_finds()
	_keep()
	if Coop.together():
		_found.rpc_id(Coop.link.other, Coop.tale.epoch, now.weapons, now.upgrades, now.amber, now.keys)

@rpc("authority", "call_remote", "reliable")
func _found(at: int, weapons: Array, upgrades: Dictionary, amber: int, keys: Array) -> void:
	if not Coop.tale.here(at):
		return
	var mine := Game.loadout
	for id: StringName in weapons:
		if id in mine.weapons:
			continue
		mine.weapons.append(id)
		var data := WeaponData.load_id(id)
		mine.loaded[id] = data.magazine
		if data.ammo:
			mine.reserve[data.ammo] = maxi(mine.reserve.get(data.ammo, 0), data.magazine * 2)
	mine.upgrades = {}
	for id: StringName in upgrades:
		var bought: Array[StringName] = []
		bought.assign(upgrades[id])
		mine.upgrades[id] = bought
	mine.amber = amber
	mine.keys.assign(keys)
	mine.changed.emit()

func _pockets(of: Loadout) -> Dictionary:
	return {loaded = of.own_loaded(), reserve = of.own_reserve(), injectors = of.injectors, flares = of.flares, current = of.current, known = of.known.duplicate()}

## Guest: how much is left, so that the host knows what there is room for and can save it.
func _report() -> void:
	var now := _pockets(Game.loadout)
	now.current = _me().arsenal.current
	if now != _carried:
		_carried = now
		_left.rpc_id(1, Coop.tale.epoch, now.loaded, now.reserve, now.injectors, now.flares, now.current, now.known)

@rpc("any_peer", "call_remote", "reliable")
func _left(at: int, loaded: Dictionary, reserve: Dictionary, injectors: int, flares: int, current: StringName, known: Array) -> void:
	if not Coop.link.heard() or Coop.guest or not Coop.tale.here(at) or not Coop.link.allow(&"left", 30):
		return
	for id in WeaponData.ALL:
		if theirs.has_weapon(id):
			theirs.loaded[id] = clampi(_whole(loaded.get(id)), 0, 99)
	for kind: StringName in Loadout.MAX_RESERVE:
		theirs.reserve[kind] = clampi(_whole(reserve.get(kind)), 0, Loadout.MAX_RESERVE[kind])
	# Over the limit, for what may be wrapped in napkins: no less than is known of already
	theirs.injectors = clampi(injectors, 0, maxi(theirs.injectors, Loadout.MAX_INJECTORS + maxi(1, Meals.pockets(1))))
	theirs.flares = clampi(flares, 0, Loadout.MAX_FLARES)
	theirs.current = current if theirs.has_weapon(current) else &""
	theirs.learn(known)
	_keep()

## Host: for the next save. Whoever lies down is helped up or goes back; nobody carries on with nothing.
func _note_health(now: float) -> void:
	if now > 0.0:
		theirs.health = now
		_keep()

static func _whole(value: Variant) -> int:
	return value if value is int else 0

## Host: somebody has picked something up. What a level put there is enough for both; what fell
## from an enemy belongs to whoever took it. False when nobody has room.
func share(what: Pickup, taker: Player) -> bool:
	if Coop.guest:
		return false
	var me := _me()
	var kind := StringName(what.kind)
	var icon := what.item if kind == &"weapon" else kind
	var found := false
	if Coop.mine(taker) or not what.dropped or kind in [&"amber", &"key", &"weapon"]:
		var text := what.give(Game.loadout, me, taker == me or _unarmed())
		if text:
			found = true
			Game.item_taken.emit(icon, text)
	if not Coop.together():
		return found
	if kind in [&"amber", &"key", &"weapon"]:
		_share()
		_got.rpc_id(Coop.link.other, Coop.tale.epoch, icon, what.title, {}, {}, 0, 0, taker == partner and kind == &"weapon")
	elif taker == partner or not what.dropped:
		var was := _pockets(theirs)
		var text := what.give(theirs, partner, false)
		if text:
			found = true
			var more := {}
			for ammo: StringName in theirs.reserve:
				more[ammo] = theirs.reserve[ammo] - was.reserve.get(ammo, 0)
			_keep()
			_got.rpc_id(Coop.link.other, Coop.tale.epoch, icon, text, more, {}, theirs.injectors - was.injectors, theirs.flares - was.flares, false)
	return found

@rpc("authority", "call_remote", "reliable")
func _got(at: int, icon: StringName, text: String, ammo: Dictionary, _spare: Dictionary, injectors: int, flares: int, draw: bool) -> void:
	if not Coop.tale.here(at):
		return
	for kind: StringName in ammo:
		Game.loadout.give_ammo(kind, ammo[kind])
	Game.loadout.give(&"injectors", injectors, Loadout.MAX_INJECTORS)
	Game.loadout.give(&"flares", flares, Loadout.MAX_FLARES)
	Game.item_taken.emit(icon, text)
	if (draw or icon in WeaponData.ALL and _unarmed()) and _me() and WeaponData.load_id(icon).slot > 0:
		_me().arsenal.select(icon)

## No gun in hand: then what the other one finds is drawn here as well. Else whoever did not take it stands there with empty hands.
func _unarmed() -> bool:
	return _me() and _me().arsenal.current in [&"", &"spanner"]

## An improvement was bought at the bench on this machine.
func bought(weapon: StringName, id: StringName) -> void:
	if Coop.guest:
		_buy.rpc_id(1, Coop.tale.epoch, weapon, id)

@rpc("any_peer", "call_remote", "reliable")
func _buy(at: int, weapon: StringName, id: StringName) -> void:
	if not Coop.link.heard() or Coop.guest or not Coop.tale.here(at) or not Coop.link.allow(&"buy", 10):
		return
	if weapon in WeaponData.ALL and Game.loadout.has_weapon(weapon):
		for u in WeaponData.load_id(weapon).upgrades:
			if u.id == id:
				Game.loadout.buy(weapon, id, u.cost)
	# Whether it was sold or not, the answer is what they have now.
	_shared = {}
	_share()
