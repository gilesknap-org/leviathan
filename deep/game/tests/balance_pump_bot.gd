extends Bot
# Also goes for the boxes of the pump hall, and for what clean kills leave, when it needs them; and to the spanner when there is nothing left.

const LOW := 12
const TOP_UP := 30

var _after: Pickup
var _look := 0.0

func setup(who: Player, skill_: StringName, seed_ := 0) -> void:
	super(who, skill_, seed_)
	_p = _p.duplicate()

## Where the thing it needs most lies, or INF.
func errand() -> Vector3:
	return _after.global_position if is_instance_valid(_after) and not _after.is_queued_for_deletion() else Vector3.INF

func _choose(delta: float) -> void:
	super(delta)
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.25
	var before := _after
	var rivets := player.arsenal.loaded(&"rivet_gun") + player.arsenal.reserve(&"rivet_gun")
	var calm := _known.is_empty()
	_after = null
	if player.health < 60.0 and Game.loadout.injectors == 0:
		_after = _closest("injector")
	if not _after and rivets < (TOP_UP if calm else LOW):
		_after = _closest("rivets")
	if _after != before:
		_path_wait = 0.0
	_p.range = 1.3 if rivets == 0 and not _after else SKILLS[skill].range

func _closest(kind: String) -> Pickup:
	var best: Pickup
	# The boxes lie in Play, what the dead leave in the fight itself; only what is in this hall
	for node: Node in Game.level.get_node("Play").get_children() + Game.level.get_node("Play/PumpFight").get_children():
		var p := node as Pickup
		if p and p.kind == kind and not p.is_queued_for_deletion() and absf(p.global_position.x - 32.0) < 13.0 and absf(p.global_position.z + 76.0) < 14.0 \
				and (not best or player.global_position.distance_to(p.global_position) < player.global_position.distance_to(best.global_position)):
			best = p
	return best

## With something to fetch it goes there, still stepping away from whoever is close.
func _avoid_walls(wish: Vector3) -> Vector3:
	if errand() != Vector3.INF and is_instance_valid(_target):
		wish = _way().normalized() * 1.2 + wish.limit_length(1.0) * 0.5
	return super(wish)
