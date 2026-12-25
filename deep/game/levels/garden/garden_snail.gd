class_name GardenSnail extends Node3D
# A lantern-snail. It goes round its patch of ground at a hand's breadth a second, and draws its horns in if somebody stands over it.
# fetch() sends it somewhere with a pebble.

signal arrived

var size := 1.0
var speed := 0.10
var age := 0.0
var _home := Vector3.INF
var _to := Vector3.INF
var _errand := false
var _up := Vector3.UP
var _yaw := 0.0
var _in := 0.0
var _time := randf() * 20.0
var _tick := randf() * 0.1
var _stone: MeshInstance3D
var _body := Node3D.new()
var _shell: MeshInstance3D
var _lamp := OmniLight3D.new()

func _ready() -> void:
	add_child(_body)
	_body.add_child(GardenLife.mesh_of("snail"))
	_shell = GardenLife.mesh_of("snail_shell")
	_body.add_child(_shell)
	_body.scale = Vector3.ONE * size
	_lamp.light_color = Color("ffd6a0")
	_lamp.light_energy = 0.9
	_lamp.omni_range = 3.2 * size
	_lamp.position.y = 0.75 * size
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 22.0
	_lamp.distance_fade_length = 8.0
	add_child(_lamp)
	_yaw = rotation.y
	add_to_group(&"biscuit_likes")

func fetch(to: Vector3, fast := 0.9) -> void:
	_to = to
	speed = fast
	_errand = true
	_stone = GardenLife.mesh_of("pebble")
	_stone.position = Vector3(0, 0.13, -0.72)
	_body.add_child(_stone)

func aim(to: Vector3) -> void:
	_to = to

func put_down() -> void:
	if not _stone:
		return
	var at := _stone.global_transform
	_stone.reparent(get_parent())
	_stone.global_transform = at
	var hit := GardenLife.floor_under(self, at.origin + Vector3.UP * 0.4, 2.0)
	if hit:
		create_tween().tween_property(_stone, "global_position", hit.position + Vector3.UP * 0.04, 0.5).set_trans(Tween.TRANS_BOUNCE)
	_stone = null
	_errand = false
	speed = 0.10
	_to = Vector3.INF
	Sfx.play(&"lantern_snail", global_position)

func _physics_process(delta: float) -> void:
	_time += delta
	age += delta
	_tick -= delta
	if _home == Vector3.INF or _tick <= 0.0:
		var who := GardenLife.friend()
		var gap := who.global_position.distance_to(global_position) if who else 99.0
		_tick = 0.05 if gap < 12.0 or _errand else 0.4
		var hit := GardenLife.floor_under(self, global_position + Vector3.UP * (3.0 if _home != Vector3.INF else 0.0), 9.0)
		if hit:
			global_position.y = hit.position.y if _home == Vector3.INF else lerpf(global_position.y, hit.position.y, 0.5)
			_up = _up.slerp(hit.normal, 0.35).normalized()
		if _home == Vector3.INF:
			_home = global_position
		_in = move_toward(_in, 1.0 if gap < 1.5 and not _errand else 0.0, _tick * 2.5)
	if _to == Vector3.INF:
		var a := randf() * TAU
		_to = _home + Vector3(cos(a), 0, sin(a)) * randf_range(0.8, 2.6)
	var d := (_to - global_position) * Vector3(1, 0, 1)
	if d.length() < 0.25:
		_to = Vector3.INF if not _errand else _to
		if _errand:
			arrived.emit()
		return
	_yaw = rotate_toward(_yaw, atan2(-d.x, -d.z), delta * (0.35 if not _errand else 1.6))
	var ahead := Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var wave := 0.75 + 0.25 * sin(_time * 2.4)
	global_position += ahead * speed * wave * (1.0 - _in) * delta
	var x := ahead.cross(_up).normalized()
	basis = Basis(x, _up, x.cross(_up))
	_body.scale = Vector3(1.0 + 0.10 * _in, 1.0 - 0.06 * _in, (1.0 + 0.05 * sin(_time * 2.4)) * (1.0 - 0.30 * _in)) * size
	_shell.rotation.x = sin(_time * 1.2) * 0.04
	_lamp.light_energy = 0.9 * (0.8 + 0.2 * sin(_time * 1.1)) * (1.0 - 0.5 * _in)
	if not _errand and randf() < delta * 0.012:
		Sfx.play(&"lantern_snail", global_position, -8.0)
