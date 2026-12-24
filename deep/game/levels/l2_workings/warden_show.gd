class_name WardenShow extends Node3D
# Behind the grating in the Sump: something pale deals with four small ones, has no interest in whoever is watching,
# and goes away again.

var _warden: Enemy
var _small: Array[Enemy] = []
var _level: Level
var _calm := 0.0
var _going := 0.0

func begin(level: Level) -> void:
	_level = level
	_warden = _bring(&"warden", level.get_node("Play/TankWarden"))
	_warden.senses.sight = 9.0
	for i in 4:
		var e := _bring(&"skitter", level.get_node("Play/TankSmall%d" % i))
		_small.append(e)
		e.told(_warden.global_position, 0.2 + 0.5 * i)
	_warden.told(_small[0].global_position, 0.6)

func _bring(id: StringName, spot: Node3D) -> Enemy:
	var e: Enemy = ShowWarden.new() if id == &"warden" else (load("res://enemies/%s.tscn" % id) as PackedScene).instantiate()
	add_child(e)
	e.global_transform = Transform3D(Basis(Vector3.UP, spot.global_rotation.y), spot.global_position + Vector3.UP * 0.05)
	e.reset_physics_interpolation()
	return e

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_warden):
		queue_free()
		return
	_small = _small.filter(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Enemy).alive)
	if _small:
		return
	_calm += delta
	if _calm > 2.5 and _going == 0.0:
		_warden.senses.sight = 0.5
		var way := Node3D.new()
		way.top_level = true
		add_child(way)
		var out := Marker3D.new()
		way.add_child(out)
		out.global_position = (_level.get_node("Play/TankExit") as Node3D).global_position
		_warden.patrol = way
		_going = 0.01
	if _going > 0.0:
		_going += delta
		var gone := _warden.global_position.distance_to((_level.get_node("Play/TankExit") as Node3D).global_position) < 1.6
		if gone or _going > 25.0 and _level.player.global_position.distance_to(_warden.global_position) > 14.0:
			_warden.queue_free()
