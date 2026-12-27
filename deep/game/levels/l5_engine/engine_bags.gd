class_name EngineBags extends Node
# Ammunition let down from the rig while the Brood Mother is fought. She is anchored and has to be shot, and with her sacs burst nothing small
# is left to beat with the spanner; so nobody's guns may stay empty here. Two bags as she wakes, then one more whenever the player runs low and
# has nothing left to pick up nearby. They are not saved: she wakes again after a reload, and so do they.

## The ring, the terrace, the drill deck. Heights are found by looking down.
const SPOTS: Array[Vector3] = [
	Vector3(0.0, 1.5, 30.0), Vector3(19.9, 1.5, 23.7), Vector3(-20.1, 1.5, 22.3), Vector3(27.0, 3.8, -18.9), Vector3(-28.6, 1.8, -16.5), Vector3(5.7, 4.8, -32.5),
	Vector3(24.9, 9.5, -1.7), Vector3(9.8, 9.5, 21.9), Vector3(25.0, 9.5, 13.9),
	Vector3(20.9, 18.5, 17.8), Vector3(22.3, 18.5, 9.4),
]
## Below this many rivets a bag is on its way. Shells do not count: they are no use against somebody 15 m up the trunk.
const LOW := 14
const EVERY := 14.0
const NEAR := 24.0

var fight: EncounterZone
var player: Player
var _wait := 0.0
var _bags: Array[Pickup] = []

func begin(zone: EncounterZone, who: Player) -> void:
	fight = zone
	player = who
	_let_down(&"rivets", 18)
	_let_down(&"shells", 6)
	_wait = EVERY

## She has moved up: what is needed there is there before the player is, whatever they still carry.
func phase(n: int) -> void:
	if n == 2:
		_drop_at(SPOTS[8], &"rivets", 18)
	elif n == 3:
		_drop_at(SPOTS[9], &"rivets", 18)
		_drop_at(SPOTS[10], &"shells", 6)
	# Nor is anybody left to meet the last of her with nothing to heal with
	if n > 1 and Coop.players().any(func(p: Player) -> bool: return p.alive and Coop.supplies(p).injectors == 0):
		_drop_at(SPOTS[7] if n == 2 else SPOTS[6], &"injector", 1)

func _physics_process(delta: float) -> void:
	if not fight or not fight.running:
		return
	_wait -= delta
	if _wait > 0.0 or Story.in_cutscene:
		return
	_wait = 1.0
	# With two of them, for whoever is short
	for who in Coop.players():
		if who.alive and _short(Coop.supplies(who)):
			player = who
			if not _something_near():
				_let_down(&"rivets", 18)
				_wait = EVERY
				return

func _short(of: Loadout) -> bool:
	return int(of.loaded.get(&"rivet_gun", 0)) + int(of.reserve.get("rivets", 0)) < LOW

func _something_near() -> bool:
	return Game.level.find_children("*", "Pickup", true, false).any(func(p: Pickup) -> bool:
		return not p.is_queued_for_deletion() and p.kind == "rivets" and _reach(p.global_position) < NEAR)

## How far that is to go, the heights counting for more than the floor.
func _reach(to: Vector3) -> float:
	var gap := to - player.global_position
	return Vector2(gap.x, gap.z).length() + absf(gap.y) * 3.0

func _let_down(kind: StringName, amount: int) -> void:
	var best := Vector3.INF
	for spot in SPOTS:
		var taken := _bags.any(func(b: Variant) -> bool: return is_instance_valid(b) and (b as Pickup).global_position.distance_to(spot) < 3.0)
		if not taken and _reach(spot) > 4.0 and (best == Vector3.INF or _reach(spot) < _reach(best)):
			best = spot
	if best != Vector3.INF:
		_drop_at(best, kind, amount)

func _drop_at(best: Vector3, kind: StringName, amount: int) -> void:
	if Coop.guest:
		return
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(best, best + Vector3.DOWN * 4.0, Layers.WORLD))
	var floor_: Vector3 = hit.position if hit else best + Vector3.DOWN * 1.4
	var bag := Pickup.new()
	bag.kind = kind
	bag.amount = amount
	bag.dropped = true
	bag.lands = floor_
	bag.name = "Dropped%d" % bag.get_instance_id()
	add_child(bag)
	bag.global_position = floor_ + Vector3.UP * 7.0
	bag.reset_physics_interpolation()
	_bags.append(bag)
	# A light on it, so that it is seen coming down
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd24a")
	lamp.light_energy = 1.6
	lamp.omni_range = 5.0
	lamp.position.y = 0.8
	bag.add_child(lamp)
	var t := bag.create_tween()
	t.tween_property(bag, "global_position", floor_, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Sfx.play(&"spanner_hit_metal", floor_, 2.0, 0.7)
