class_name Loadout extends RefCounted
# What Marlow carries. Serialised into saves; missing fields fall back to defaults.

signal changed

const MAX_INJECTORS := 3
const MAX_FLARES := 6
## What this one player has had and been told, for as long as the game lasts: that they once had an injector or a flare, threw one, and
## what Hints said of flares. It goes with them, whoever hosts, and dying does not undo it.
const LESSONS: Array[StringName] = [&"had_injector", &"had_flare", &"threw_flare", &"hint_flare", &"hint_flare_again"]
const MAX_RESERVE := {rivets = 60, shells = 16}

var weapons: Array[StringName] = []
var current := &""
var loaded := {}
var reserve := {rivets = 0, shells = 0}
var injectors := 0
var flares := 0
var amber := 0
var keys: Array[StringName] = []
var upgrades := {}
var health := 100.0
## While a shooting gallery lends ammunition: how much of that kind is their own, {loaded, reserve}. Saves and the other's game are told of this.
var own := {}
## Which of LESSONS.
var known: Array[StringName] = []

func knows(id: StringName) -> bool:
	return id in known

func learn(ids: Array) -> void:
	for id: Variant in ids:
		if StringName(str(id)) in LESSONS and StringName(str(id)) not in known:
			known.append(StringName(str(id)))

## The same things for somebody new, who has been told nothing.
func for_another() -> Loadout:
	var out := from_dict(to_dict())
	out.known.clear()
	return out

func has_weapon(id: StringName) -> bool:
	return id in weapons

func give_weapon(id: StringName) -> bool:
	if id in weapons:
		return false
	weapons.append(id)
	changed.emit()
	return true

func give_ammo(kind: StringName, amount: int) -> int:
	# What is found while some is lent goes to their own
	var to: Dictionary = own.reserve if own and own.reserve.has(kind) else reserve
	var room: int = MAX_RESERVE.get(kind, 0) - to.get(kind, 0)
	var taken := clampi(amount, 0, maxi(room, 0))
	if taken > 0:
		to[kind] = to.get(kind, 0) + taken
		changed.emit()
	return taken

func give(field: StringName, amount: int, limit: int) -> int:
	var taken := clampi(amount, 0, maxi(limit - int(get(field)), 0))
	if taken > 0:
		set(field, int(get(field)) + taken)
		changed.emit()
	return taken

## No less than this of each. Ammunition counts what is in the weapon, and only for a weapon that is carried.
func fill_to(least: Dictionary) -> void:
	health = maxf(health, least.health)
	injectors = maxi(injectors, least.get("injectors", 0))
	for weapon: StringName in [&"rivet_gun", &"breacher"]:
		var kind := &"rivets" if weapon == &"rivet_gun" else &"shells"
		if has_weapon(weapon):
			reserve[kind] = maxi(reserve.get(kind, 0), least.get(kind, 0) - int(loaded.get(weapon, 0)))
	changed.emit()

func give_key(id: StringName) -> void:
	if id not in keys:
		keys.append(id)
		changed.emit()

func has_upgrade(weapon: StringName, id: StringName) -> bool:
	return id in upgrades.get(weapon, [])

func buy(weapon: StringName, id: StringName, cost: int) -> bool:
	if amber < cost or has_upgrade(weapon, id):
		return false
	amber -= cost
	if not upgrades.has(weapon):
		upgrades[weapon] = []
	upgrades[weapon].append(id)
	changed.emit()
	return true

func own_loaded() -> Dictionary:
	return loaded.merged(own.get("loaded", {}), true)

func own_reserve() -> Dictionary:
	return reserve.merged(own.get("reserve", {}), true)

func to_dict() -> Dictionary:
	return {
		weapons = weapons.map(func(w: StringName) -> String: return w), current = String(current),
		loaded = own_loaded(), reserve = own_reserve(), injectors = injectors, flares = flares,
		amber = amber, keys = keys.map(func(k: StringName) -> String: return k),
		upgrades = upgrades.duplicate(true), health = health, known = known.map(func(id: StringName) -> String: return id),
	}

static func from_dict(data: Dictionary) -> Loadout:
	var out := Loadout.new()
	for w: Variant in data.get("weapons", []):
		out.weapons.append(StringName(str(w)))
	for k: Variant in data.get("keys", []):
		out.keys.append(StringName(str(k)))
	out.current = StringName(str(data.get("current", "")))
	for k: Variant in data.get("loaded", {}):
		out.loaded[StringName(str(k))] = int(data.loaded[k])
	for k: Variant in data.get("reserve", {}):
		out.reserve[StringName(str(k))] = int(data.reserve[k])
	for w: Variant in data.get("upgrades", {}):
		var ids: Array[StringName] = []
		for id: Variant in data.upgrades[w]:
			ids.append(StringName(str(id)))
		out.upgrades[StringName(str(w))] = ids
	out.injectors = int(data.get("injectors", 0))
	out.flares = int(data.get("flares", 0))
	out.amber = int(data.get("amber", 0))
	out.health = float(data.get("health", 100.0))
	out.learn(data.get("known", []))
	return out
