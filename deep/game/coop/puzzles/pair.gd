class_name Pair
# The two players by slot: 0 is Marlow, 1 is Moss. In a real game this only asks `Coop`. With no session, everyone in group
# "player" counts, which is how the tests put two on one machine.

static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func active() -> bool:
	return players().size() > 1

static func players() -> Array[Player]:
	if Coop.active:
		return Coop.players()
	var out: Array[Player] = []
	for p: Node in _tree().get_nodes_in_group(&"player"):
		if p is Player and p.is_inside_tree() and not p.is_queued_for_deletion():
			out.append(p)
	return out

static func slot_of(player: Node) -> int:
	return Coop.number(player) if Coop.active else int(player.get_meta(&"coop_slot", 0))

static func by_slot(slot: int) -> Player:
	for p in players():
		if slot_of(p) == slot:
			return p
	return null

static func partner_of(player: Node) -> Player:
	for p in players():
		if p != player:
			return p
	return null

static func is_up(player: Node) -> bool:
	return is_instance_valid(player) and player.is_inside_tree() and player.alive

static func is_local(player: Node) -> bool:
	return Coop.mine(player)

## Standing on something. A partner from another machine says so themselves.
static func grounded(player: Player) -> bool:
	return player.motor.on_ground if player is CoopPartner else player.is_on_floor()

## Both are up and in here.
static func both_in(room: AABB) -> bool:
	return active() and players().all(func(p: Player) -> bool: return is_up(p) and room.has_point(p.global_position))

## Something for Tully to say to two, asked for on every tick for as long as it still fits. Story says it once, when nobody
## else speaks and nothing fights. Whatever waited before it goes first. `alone`: also to one of them while the other is not
## there yet.
static func hear(id: StringName, fits: bool, alone := false) -> void:
	# Its words may still be on their way
	if Coop.guest or Story.line("direct", id).is_empty():
		return
	if not fits or not (Coop.together() or alone and Coop.paired):
		Story.cancel(id)
	elif not Story.pending():
		Story.direct(id)
