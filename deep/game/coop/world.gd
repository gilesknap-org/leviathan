class_name CoopWorld extends Node
# Keeps the level's things in step: what they would save, what is moving, and what is switched
# on. The host looks at them a few times a second and tells the guest what changed.
# Also carries Coop.ask() and Coop.tell().

const SWEEP := 6
const MOVES_PER_SECOND := 20
const CHUNK := 30
## Longer than any door takes: a guest whose level has drifted from the host's is put right.
const PATIENCE := 1.5

## key -> value, as the guest was last told.
var known := {}
var movers: Array[Node3D] = []

var _sent := {}
var _toggles := {}
var _live := {}
var _still: Array[Transform3D] = []
var _rest: Array[int] = []
var _tracks: Array[CoopTrack] = []
var _pace := CoopPace.new(1.0 / MOVES_PER_SECOND)
var _tick := 0
var _nodes := {}
var _wrong := {}
var _busy := 0
var _hums := {}
## Guest: which doors the host has sealed.
var _sealed := {}
## What enemies and people have dropped: number -> Pickup. The numbers go on from level to level, so that none is meant twice.
var _drops := {}
var _next_drop := 1

func _ready() -> void:
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is Pickup and node.dropped and Coop.active and Coop.host:
			_lay.call_deferred(node))

# ---- naming nodes ------------------------------------------------------

## A node's place below the level, the same on both machines. Children named by the engine are
## counted instead.
static func path_of(node: Node) -> String:
	var bits: PackedStringArray = []
	while node and not node is Level:
		var part := String(node.name)
		if part.begins_with("@"):
			var index := 0
			for sibling in node.get_parent().get_children():
				if sibling == node:
					break
				index += int(String(sibling.name).begins_with("@"))
			part = "#%d" % index
		bits.append(part)
		node = node.get_parent()
	if not node:
		return ""
	bits.reverse()
	return "/".join(bits)

static func node_at(path: String) -> Node:
	var node := Game.level
	if not is_instance_valid(node) or path.is_empty() or path.length() > 400:
		return null
	for part in path.split("/"):
		if part.is_empty() or part == ".." or part == ".":
			return null
		var next: Node
		if part.begins_with("#"):
			var index := int(part.substr(1))
			for child in node.get_children():
				if String(child.name).begins_with("@"):
					if index == 0:
						next = child
						break
					index -= 1
		else:
			next = node.get_node_or_null(NodePath(part))
		if not next:
			return null
		node = next
	return node

# ---- ask and tell ------------------------------------------------------

func ask(node: Node, what: StringName, value: Variant, often: bool) -> void:
	if not Coop.tale.settled():
		return
	if often:
		_ask_often.rpc_id(1, Coop.tale.epoch, path_of(node), what, value)
	else:
		_ask.rpc_id(1, Coop.tale.epoch, path_of(node), what, value)

@rpc("any_peer", "call_remote", "reliable")
func _ask(epoch: int, path: String, what: StringName, value: Variant) -> void:
	_asked(epoch, path, what, value)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _ask_often(epoch: int, path: String, what: StringName, value: Variant) -> void:
	_asked(epoch, path, what, value)

func _asked(epoch: int, path: String, what: StringName, value: Variant) -> void:
	if not Coop.link.heard() or Coop.guest or not Coop.tale.here(epoch) or not Coop.link.allow(&"ask", 180) or not CoopLink.plain(value):
		return
	var node := node_at(path)
	if node and node.has_method(&"coop_asked") and Coop.together():
		node.call(&"coop_asked", Coop.people.partner, what, value)

func tell(node: Node, what: StringName, value: Variant, often: bool) -> void:
	if not Coop.together():
		return
	if often:
		_tell_often.rpc_id(Coop.link.other, Coop.tale.epoch, "." if node is Level else path_of(node), what, value)
	else:
		_tell.rpc_id(Coop.link.other, Coop.tale.epoch, "." if node is Level else path_of(node), what, value)

@rpc("authority", "call_remote", "reliable")
func _tell(epoch: int, path: String, what: StringName, value: Variant) -> void:
	_told(epoch, path, what, value)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _tell_often(epoch: int, path: String, what: StringName, value: Variant) -> void:
	_told(epoch, path, what, value)

func _told(epoch: int, path: String, what: StringName, value: Variant) -> void:
	if not Coop.tale.here(epoch):
		return
	var node := Game.level if path == "." else node_at(path)
	if node and node.has_method(&"coop_told"):
		node.call(&"coop_told", what, value)

# ---- a new level -------------------------------------------------------

## The level has just been built, on either machine.
func enter(level: Level) -> void:
	_sent.clear()
	_toggles.clear()
	_live.clear()
	_nodes.clear()
	_wrong.clear()
	_hums.clear()
	_drops.clear()
	_sealed.clear()
	movers.clear()
	_still.clear()
	_rest.clear()
	_tracks.clear()
	_pace = CoopPace.new(1.0 / MOVES_PER_SECOND)
	known = Game.level_states.get(String(level.level_id), {}).get("items", {}).duplicate() if Coop.guest else {}
	if Coop.guest:
		_calm(level)

## Take the deciding out of the guest's copy of the level.
func _calm(level: Level) -> void:
	for node in level.find_children("*", "Area3D", true, false):
		if node.is_in_group(&"coop_local"):
			continue
		if node is EncounterZone or node is Checkpoint or node is Secret or node.get_script() == TriggerVolume:
			node.monitoring = false
			node.set_physics_process(false)
		elif node is HazardVolume:
			node.set_physics_process(false)
	for node in level.find_children("*", "Node3D", true, false):
		if node is Pickup or node is ElevatorPlatform or node is ExplosiveBarrel or node is Door:
			node.set_physics_process(false)

## Tell a guest who has just arrived everything at once.
func greet() -> void:
	_sent.clear()
	_toggles.clear()
	_live.clear()
	var level := Game.level as Level
	var all := {}
	for node in get_tree().get_nodes_in_group(&"persistent"):
		if level.is_ancestor_of(node):
			_look(node, all)
	for key: String in level._loose:
		if level._loose[key] != null:
			all[key] = level._loose[key]
			_sent[key] = all[key]
	_state.rpc_id(Coop.link.other, Coop.tale.epoch, all, _look_live(level, true), _look_toggles(level))
	movers.clear()
	_still.clear()
	_rest.clear()
	for node in level.find_children("*", "Node3D", true, false):
		if _moves(node):
			movers.append(node)
			_still.append(Transform3D())
			_rest.append(0)
	_movers.rpc_id(Coop.link.other, Coop.tale.epoch, movers.map(path_of))
	for id: int in _drops:
		_tell_drop(id)

static func _moves(node: Node) -> bool:
	if node.is_in_group(&"coop_moving"):
		return true
	if node.is_in_group(&"coop_local"):
		return false
	if node is ElevatorPlatform or node is WaterVolume:
		return true
	if node is AnimatableBody3D:
		var up := node.get_parent()
		while up and not up is Level:
			if up is Door:
				return false
			up = up.get_parent()
		return true
	return false

# ---- what has been dropped ---------------------------------------------
# No level put it there and no save knows it, so it has no place to be known by.

func _lay(node: Variant) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or not is_instance_valid(Game.level) or not Game.level.is_ancestor_of(node):
		return
	var id := _next_drop
	_next_drop += 1
	_drops[id] = node
	# Else it would be counted among the nameless things beside it, which are found by their number: path_of()
	node.name = "Drop%d" % id
	node.tree_exited.connect(func() -> void:
		if _drops.erase(id) and Coop.together():
			_taken_up.rpc_id(Coop.link.other, Coop.tale.epoch, id))
	_tell_drop(id)

func _tell_drop(id: int) -> void:
	var p: Pickup = _drops[id]
	if Coop.together() and not p.is_queued_for_deletion():
		_lies.rpc_id(Coop.link.other, Coop.tale.epoch, id, String(p.kind), p.amount, p.global_position)

@rpc("authority", "call_remote", "reliable")
func _lies(epoch: int, id: int, kind: String, amount: int, at: Vector3) -> void:
	if not Coop.tale.here(epoch) or _drops.has(id) or StringName(kind) not in Pickup.AUTO:
		return
	var p := Pickup.new()
	p.name = "Drop%d" % id
	p.kind = kind
	p.amount = amount
	p.dropped = true
	p.position = at
	Game.level.add_child(p)
	# Only to be seen: who takes it, and when it is gone, is for the host to say
	p.set_physics_process(false)
	_drops[id] = p

@rpc("authority", "call_remote", "reliable")
func _taken_up(epoch: int, id: int) -> void:
	if Coop.tale.here(epoch) and is_instance_valid(_drops.get(id)):
		_drops[id].queue_free()
		_drops.erase(id)

# ---- the host looks ----------------------------------------------------

func _physics_process(delta: float) -> void:
	_tick += 1
	if not Coop.together() or not is_instance_valid(Game.level):
		return
	if Coop.guest:
		_glide(delta)
		if _tick % 30 == 0:
			_put_right()
		return
	var level := Game.level as Level
	_sweep(level, _tick % SWEEP)
	if _tick % (60 / MOVES_PER_SECOND) == 0:
		_send_moves()

func _sweep(level: Level, turn: int) -> void:
	var changed := {}
	var list := get_tree().get_nodes_in_group(&"persistent")
	for i in range(turn, list.size(), SWEEP):
		if level.is_ancestor_of(list[i]):
			_look(list[i], changed)
	if turn == 0:
		for key: String in level._loose:
			if not _same(_sent.get(key), level._loose[key]):
				_sent[key] = level._loose[key]
				changed[key] = level._loose[key]
	var live := _look_live(level, false) if turn == 1 else {}
	var toggles := _look_toggles(level) if turn == 2 else {}
	if changed or live or toggles:
		_state.rpc_id(Coop.link.other, Coop.tale.epoch, changed, live, toggles)

func _look(node: Node, into: Dictionary) -> void:
	if not node.has_method(&"save_state") or node.is_queued_for_deletion():
		return
	var key: String = node.save_key()
	var value: Variant = node.save_state()
	if not _same(_sent.get(key), value):
		_sent[key] = value.duplicate(true) if value is Dictionary or value is Array else value
		into[key] = _sent[key]

static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b

## What fights, doors and lifts are doing now, which saves leave out.
func _look_live(level: Level, all: bool) -> Dictionary:
	var out := {}
	for node in get_tree().get_nodes_in_group(&"persistent"):
		var now: Variant
		if node is EncounterZone:
			now = [node.running, node.wave]
		elif node is Door:
			now = node.sealed
		elif node is ElevatorPlatform:
			now = [node.moving, node.at_end]
		else:
			continue
		if not level.is_ancestor_of(node):
			continue
		var path := path_of(node)
		if all or _live.get(path) != now:
			_live[path] = now
			out[path] = now
	return out

## Things that a level's script turns on and off.
func _look_toggles(level: Level) -> Dictionary:
	var out := {}
	for group: StringName in [&"interactable", &"grapple_point", &"hazard"]:
		for node in get_tree().get_nodes_in_group(group):
			var key := &"active" if node is HazardVolume else &"enabled"
			var on: Variant = node.get(key)
			if not on is bool or _toggles.get(node.get_instance_id()) == on or not level.is_ancestor_of(node) or node is AcidPool or node is PuzzlePiece:
				continue
			_toggles[node.get_instance_id()] = on
			out[path_of(node)] = on
	return out

# ---- the guest shows ---------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _state(epoch: int, items: Dictionary, live: Dictionary, toggles: Dictionary) -> void:
	if not Coop.tale.here(epoch):
		return
	begin_showing()
	for key: String in items:
		var was: Variant = known.get(key)
		known[key] = items[key]
		var node := _find(key)
		if node and not _same(was, items[key]):
			show(node, items[key])
	for path: String in live:
		var node := node_at(path)
		if node:
			_show_live(node, live[path])
	for path: String in toggles:
		var node := node_at(path)
		if node:
			node.set(&"active" if node is HazardVolume else &"enabled", toggles[path])
	end_showing()

## While the host's word is carried out here, sounds and bursts are left to the ones it sends.
func begin_showing() -> void:
	_busy += 1
	Coop.telling = true
	Sfx.muted = true
	Fx.muted = true

func end_showing() -> void:
	_busy -= 1
	if _busy <= 0:
		_busy = 0
		Coop.telling = false
		Sfx.muted = false
		Fx.muted = false

func _find(key: String) -> Node:
	var node: Variant = _nodes.get(key)
	if is_instance_valid(node) and node.is_inside_tree():
		return node
	_nodes.clear()
	for n in get_tree().get_nodes_in_group(&"persistent"):
		if Game.level.is_ancestor_of(n):
			_nodes[n.save_key()] = n
	return _nodes.get(key)

## Bring one thing to the state it has on the host, as it would look if it happened here.
func show(node: Node, value: Variant) -> void:
	if node.is_queued_for_deletion():
		return
	if node.has_method(&"show_state"):
		node.call(&"show_state", value)
	elif node is Door:
		node._set_open(bool(value))
	elif node is Switch:
		if node.is_on != bool(value):
			node.spent = true
			node.throw(bool(value))
	elif value == null:
		return
	elif node is EncounterZone:
		# One that is only "running" is shown by _show_live.
		if value is bool and value and not node.done:
			node.done = true
			node.running = false
			for door: Door in node.lock_doors:
				if door:
					door.seal(false)
			node.completed.emit()
	elif node is ElevatorPlatform:
		pass
	elif node is Pickup:
		if node.left < 0:
			node.taken.emit()
		Persistent.remember(node, value)
		if value is Dictionary:
			node.left = int(value.get("left", 1))
		else:
			node.queue_free()
	elif node is Breakable:
		node.drops = &""
		node.smash()
	elif node is ExplosiveBarrel:
		Persistent.remember(node, value)
		node.exploded.emit()
		node.queue_free()
	elif node.has_method(&"load_state"):
		node.load_state(value)

func _show_live(node: Node, now: Variant) -> void:
	if node is EncounterZone and now is Array:
		if now[0] and not node.running:
			# Its doors have their own word: a fight may begin before anybody is inside, and they stay open until then
			node.running = true
			node.started.emit()
		elif not now[0]:
			node.running = false
		if now[1] != node.wave:
			node.wave = now[1]
			node.wave_started.emit(node.wave)
	elif node is Door:
		_sealed[node.get_instance_id()] = bool(now)
		node.sealed = bool(now)
		node._show_lock()
	elif node is ElevatorPlatform and now is Array:
		var was: bool = node.moving
		node.moving = now[0]
		node.at_end = now[1]
		node._t = float(node.at_end)
		if now[0] and not was:
			_hums[node] = Sfx.loop(&"elevator_loop", node)
			node.departed.emit(not node.at_end)
		elif was and not now[0]:
			if is_instance_valid(_hums.get(node)):
				_hums[node].queue_free()
			node.arrived.emit(node.at_end)

## A guest's level script may do a thing early, or not at all. The host's word stands.
func _put_right() -> void:
	for node in get_tree().get_nodes_in_group(&"persistent"):
		if not Game.level.is_ancestor_of(node) or node.is_queued_for_deletion():
			continue
		var key: String = node.save_key()
		var want: Variant = known.get(key)
		# A level's script seals doors for what it sees here
		if node is Door and _sealed.get(node.get_instance_id(), node.sealed) != node.sealed:
			_show_live(node, _sealed[node.get_instance_id()])
		if node is ElevatorPlatform or _same(node.save_state(), want) or (want == null and not node.has_method(&"show_state") and not node is Door):
			_wrong.erase(key)
			continue
		_wrong[key] = _wrong.get(key, 0.0) + 0.5
		if _wrong[key] > PATIENCE and (known.has(key) or not node is Door):
			_wrong.erase(key)
			begin_showing()
			show(node, want)
			end_showing()

# ---- moving things -----------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _movers(epoch: int, paths: Array) -> void:
	if not Coop.tale.here(epoch):
		return
	movers.clear()
	_tracks.clear()
	for path: String in paths:
		var node := node_at(path) as Node3D
		movers.append(node)
		_tracks.append(CoopTrack.new())
		if node:
			# It goes where the host says and nowhere else.
			node.set_physics_process(false)
			node.set_process(node is WaterVolume)

func mover_id(node: Node) -> int:
	return movers.find(node) if node is Node3D else -1

func mover(id: int) -> Node3D:
	return movers[id] if id >= 0 and id < movers.size() and is_instance_valid(movers[id]) else null

func _send_moves() -> void:
	var out := PackedFloat32Array()
	for i in movers.size():
		if not is_instance_valid(movers[i]):
			continue
		var at := movers[i].transform
		if at.is_equal_approx(_still[i]):
			_rest[i] += 1
			# Said twice more, should the last word be lost, and then now and again.
			if _rest[i] > 2 and (_tick + i * 3) % 120 != 0:
				continue
		else:
			_rest[i] = 0
			_still[i] = at
		var turn := at.basis.get_rotation_quaternion()
		out.append_array([i, at.origin.x, at.origin.y, at.origin.z, turn.x, turn.y, turn.z, turn.w])
		if out.size() >= CHUNK * 8:
			_moved.rpc_id(Coop.link.other, Coop.tale.epoch, Coop.link.stamp(), out)
			out = PackedFloat32Array()
	if out:
		_moved.rpc_id(Coop.link.other, Coop.tale.epoch, Coop.link.stamp(), out)

@rpc("authority", "call_remote", "unreliable", 1)
func _moved(epoch: int, sent: float, moves: PackedFloat32Array) -> void:
	if not Coop.tale.here(epoch):
		return
	_pace.note(sent)
	for i in range(0, moves.size() - 7, 8):
		var id := int(moves[i])
		if id >= 0 and id < _tracks.size():
			_tracks[id].add(sent, Vector3(moves[i + 1], moves[i + 2], moves[i + 3]),
				Quaternion(moves[i + 4], moves[i + 5], moves[i + 6], moves[i + 7]).normalized())

func _glide(delta: float) -> void:
	var now := _pace.time(delta)
	for i in _tracks.size():
		var node := movers[i]
		if not is_instance_valid(node) or _tracks[i].empty():
			continue
		var at := _tracks[i].sample(now)
		var size := node.transform.basis.get_scale()
		node.transform = Transform3D(at.basis.scaled_local(size), at.origin)
