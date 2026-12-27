class_name FeverEscort extends Node
# The wardens who come along after the truce. They walk with the player by themselves (Warden._tick_idle); this keeps count
# of who still lives through saves, brings them after the player when a ride or a climb has parted them, and mends them
# where a node has been healed. Losing them all costs the way out they know.

const NAMES: Array[String] = ["A", "B"]
const HOMES: Array[Vector3] = [Vector3(-5, 0.1, 19), Vector3(5, 0.1, 21)]
## Each part of the hub's shape where a warden may turn up when nobody is looking: [near this, stand here, and here].
var spots: Array = []
var alive := {}
var level: Level
var _wait := 0.0

func _ready() -> void:
	add_to_group(&"persistent")

func save_key() -> String:
	return "FeverEscort"

func save_state() -> Variant:
	var lost: Array = []
	for id in NAMES:
		if Game.flag(StringName("l4_lost_" + id)):
			lost.append(id)
	return {lost = lost}

func load_state(_value: Variant) -> void:
	pass                                         # the flags carry it

func living() -> Array:
	return alive.values().filter(func(w: Variant) -> bool: return is_instance_valid(w) and w.alive)

func survivors() -> int:
	return NAMES.filter(func(id: String) -> bool: return not Game.flag(StringName("l4_lost_" + id))).size()

## Take over a warden already standing in the level.
func adopt(id: String, w: Warden) -> void:
	alive[id] = w
	w.dormant = false
	w.patrol = null
	# Friends in a doorway must not hold the player up
	_let_by(w)
	w.died.connect(func(_e: Enemy) -> void:
		Game.set_flag(StringName("l4_lost_" + id))
		_update())
	_update()

func _let_by(w: Warden) -> void:
	for p in Coop.players():
		w.add_collision_exception_with(p)
		p.add_collision_exception_with(w)

## After loading a save the pair stand by the player.
func bring_back() -> void:
	if Coop.guest:
		return                                   # the host's come over by themselves
	for id in NAMES:
		if Game.flag(StringName("l4_lost_" + id)) or alive.has(id):
			continue
		var w: Warden = (load("res://enemies/warden.tscn") as PackedScene).instantiate()
		w.name = "Escort" + id
		level.add_child(w)
		w.global_position = _ground(level.player, alive.size())
		w.reset_physics_interpolation()
		adopt(id, w)

func _update() -> void:
	Game.set_flag(&"l4_escort", survivors() > 0)

func _ground(whom: Player, n: int) -> Vector3:
	var near := whom.global_position
	var map := level.get_world_3d().navigation_map
	for r: float in [4.0, 6.0, 3.0]:
		for i in 8:
			var a := i * PI / 4.0 + n * 1.3 + PI * 0.5
			var at := near + (Vector3(sin(whom.view.yaw + a), 0, cos(whom.view.yaw + a))) * r
			var on := NavigationServer3D.map_get_closest_point(map, at)
			if on.distance_to(at) < 1.0 and absf(on.y - near.y) < 1.5:
				return on + Vector3.UP * 0.1
	return NavigationServer3D.map_get_closest_point(map, near) + Vector3.UP * 0.1

## Put one a few steps behind the player.
func fetch(w: Warden) -> void:
	w.global_position = _ground(Coop.nearest(w.global_position), 0 if w == alive.get("A") else 1)
	w.velocity = Vector3.ZERO
	w.reset_physics_interpolation()

func heal() -> void:
	for w: Warden in living():
		w.health = w.max_health

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not level or not is_instance_valid(level.player):
		return
	_wait = 1.0
	if Coop.guest:
		# Those here only show what the host's do, but they stand in the way like any other
		for w: Warden in level.find_children("*", "Warden", true, false):
			if Game.flag(&"warden_truce") and not w.dormant:
				_let_by(w)
		return
	var eyes := Coop.watchers(get_viewport().get_camera_3d())
	for w: Warden in living():
		var p := Coop.nearest(w.global_position).global_position
		var gap := w.global_position.distance_to(p)
		var path_far := gap > 46.0 or (gap > 14.0 and absf(w.global_position.y - p.y) > 6.0 and w.state == Enemy.State.IDLE)
		if not path_far:
			continue
		for spot: Array in spots:
			if p.distance_to(spot[0]) < spot[1] and w.global_position.distance_to(spot[2]) > 12.0:
				var to: Vector3 = spot[2] + Vector3(1.6 * (1 if w == alive.get("B") else -1), 0.1, 0)
				if eyes.any(func(eye: Camera3D) -> bool: return eye and (EncounterZone._seen(eye, to) or EncounterZone._seen(eye, w.global_position))):
					continue
				w.global_position = to
				w.velocity = Vector3.ZERO
				w.reset_physics_interpolation()
				break
