extends Node
# See roam.gd.

const LEG := 40
const KEYS: Array[StringName] = [&"move_forward", &"jump", &"sprint", &"dash"]

var _player: Player
var _found := {}
var _held := 0
var _needless := 0
var _caught := false
var _home := Vector3.ZERO
var _start := Vector3.ZERO

func play(args: PackedStringArray) -> int:
	var opt := {level = "", seed = "1", seconds = "1500", near = ""}
	for a in args:
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.volatile = true
	SaveFile.path = "user://roam_%d.json" % OS.get_process_id()
	SaveFile.erase()
	Game.difficulty = Tuning.STANDARD
	Game.level_id = StringName(opt.level)
	var file := Game.level_path(Game.level_id)
	var level: Level = (load(file) as PackedScene).instantiate()
	level.intro_cutscene = &""
	add_child(level)
	_player = level.player
	_player.invulnerable = true
	_player.motor.caught.connect(func() -> void: _caught = true)
	# Nobody to fight, and nothing begins or ends because somebody runs through it
	for area: Area3D in level.find_children("*", "Area3D", true, false):
		if area is TriggerVolume and not area is Ladder and not area is WindVolume:
			area.set_deferred(&"monitoring", false)
	await _ticks(20)
	_home = _player.global_position
	var spots: Array[Vector3] = []
	var near: PackedFloat64Array = opt.near.split_floats(",")
	var floors := file.get_base_dir().path_join("nav.res")
	for v in (load(floors) as NavigationMesh).get_vertices() if ResourceLoader.exists(floors) else PackedVector3Array([_player.global_position]):
		if near.size() < 4 or v.distance_to(Vector3(near[0], near[1], near[2])) < near[3]:
			spots.append(v)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opt.seed)
	var legs := 0
	var tries := 0
	var real := 0
	while legs * LEG < float(opt.seconds) * 60.0:
		tries += 1
		_keys([])
		_player.place(Transform3D(Basis.IDENTITY, spots[rng.randi() % spots.size()] + Vector3.UP * 0.1))
		_player.motor.settle()
		if not _player.motor._fits(_player.global_position, PlayerMotor.STAND_HEIGHT + 0.1):
			continue
		await _ticks(5)
		_start = _player.global_position
		real += int(_on_foot())
		for i in 8:
			legs += 1
			if await _leg(rng):
				break
	_keys([])
	print("ROAM %s seed %s: %d starts (%d to be reached on foot), %.0f min, %d places, needless %d times, held for good %d times" % [opt.level, opt.seed, tries, real, legs * LEG / 3600.0, _found.size(), _needless, _held])
	SaveFile.erase()
	return 1 if _held or not _player.controlled else 0

func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		for e in get_tree().get_nodes_in_group(&"enemy"):
			e.queue_free()

func _keys(down: Array) -> void:
	for k in KEYS:
		if k in down:
			Input.action_press(k)
		else:
			Input.action_release(k)

## One way for two thirds of a second. True when the body will not move again.
func _leg(rng: RandomNumberGenerator) -> bool:
	var from := _player.global_position
	var way := rng.randi() % 4
	_player.view.set_facing(rng.randf() * TAU, 0.0)
	for i in LEG:
		_keys([&"move_forward"] + ([&"sprint"] if way in [1, 2] else []) + ([&"jump"] if way == 2 and i % 20 < 10 else []) + ([&"dash"] if way == 3 and i < 10 else []))
		await _ticks(1)
		if _caught:
			await _was_it_needed()
			return false
	if _player.global_position.distance_to(from) > 0.02:
		return false
	# Only a wall, or no way out at all?
	for k in 8:
		var gone := await _push(k, true, false)
		if _caught:
			_caught = false
			_note("ducked only when pushing another way")
		if gone > 0.1:
			return false
	_held += 1
	_note("HELD FOR GOOD (%s from where the level begins)" % ("on foot" if _on_foot() else "NO way on foot"))
	return true

## Whether somebody who walks from where the level begins could come to where this try began.
func _on_foot() -> bool:
	var path := NavigationServer3D.map_get_path(_player.get_world_3d().navigation_map, _home, _start, true)
	return path.size() > 0 and path[-1].distance_to(_start) < 1.0

func _push(side: int, jumps: bool, upright: bool) -> float:
	var from := _player.global_position
	_player.view.set_facing(TAU * side / 8.0, 0.0)
	for i in 40:
		if upright:
			_player.motor._ducked = false
			_player.motor._caught = -1.0
		_keys([&"move_forward"] + ([&"jump"] if jumps and i > 20 else []))
		await _ticks(1)
	return _player.global_position.distance_to(from)

## They ducked by themselves. From the same place, how far does one get on each side who does not?
func _was_it_needed() -> void:
	var at := _player.global_position
	var line := ""
	var most := 0.0
	for jumps: bool in [false, true]:
		line += ", jumping" if jumps else " upright"
		for k in 8:
			_player.place(Transform3D(Basis.IDENTITY, at))
			_player.motor.settle()
			_player.motor.crouched = false
			_player.motor.height = PlayerMotor.STAND_HEIGHT
			_player.motor._set_height(PlayerMotor.STAND_HEIGHT)
			var gone := await _push(k, jumps, true)
			line += " %.1f" % gone
			most = maxf(most, gone)
	_player.global_position = at
	_needless += int(most > 0.3)
	_note(("ducked and need not have:" if most > 0.3 else "ducked and had to:") + line)
	_caught = false

func _note(what: String) -> void:
	var at := _player.global_position
	var key := "%s %s" % [at.snappedf(0.5), what.left(12)]
	if not _found.has(key):
		var by: Array[String] = []
		for i in _player.get_slide_collision_count():
			var hit := _player.get_slide_collision(i)
			by.append("%s %s" % [(hit.get_collider() as Node).name if hit.get_collider() else &"?", hit.get_normal().snappedf(0.1)])
		print("ROAM %s at %s: %s, %.1f m from the start, touching %s" % [Game.level_id, at.snappedf(0.01), what, at.distance_to(_start), by])
	_found[key] = true
