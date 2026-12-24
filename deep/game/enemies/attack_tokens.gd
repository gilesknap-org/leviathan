class_name AttackTokens
# Limits how many enemies commit to a target at once, and how quickly one follows another.
# Counts per target, so allies fighting each other do not use up the player's.

static var _held := {}
static var _last := {}

static func request(target: Node, who: Node, ranged := false) -> bool:
	var key := _key(target, ranged)
	_prune(key)
	var holders: Dictionary = _held.get_or_add(key, {})
	if holders.has(who.get_instance_id()):
		return true
	var limit := int(Tuning.value(&"ranged_tokens" if ranged else &"melee_tokens"))
	if holders.size() >= limit:
		return false
	# Both kinds share the gap, so a spit never lands in the same instant as a leap begins.
	if _now() - float(_last.get(target.get_instance_id(), -100.0)) < Tuning.value(&"attack_gap"):
		return false
	holders[who.get_instance_id()] = true
	_last[target.get_instance_id()] = _now()
	return true

static func release(who: Node) -> void:
	for key: String in _held:
		(_held[key] as Dictionary).erase(who.get_instance_id())

static func count(target: Node, ranged := false) -> int:
	var key := _key(target, ranged)
	_prune(key)
	return (_held.get(key, {}) as Dictionary).size()

static func clear() -> void:
	_held.clear()
	_last.clear()

static func _key(target: Node, ranged: bool) -> String:
	return "%d/%s" % [target.get_instance_id(), ranged]

static func _prune(key: String) -> void:
	if not _held.has(key):
		return
	for id: int in (_held[key] as Dictionary).keys():
		if not is_instance_id_valid(id):
			_held[key].erase(id)

## Game time, so hit-stop and pausing hold the gap too.
static func _now() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
