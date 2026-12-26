class_name HeightsParade extends Node3D
# The parade: the shed opens, the float rolls out with Haldie on it, he gets down, and it goes wrong.

signal won

@export var haldie: HeightsHaldie
@export var fight: EncounterZone
## Where the float goes, in level space. It starts at the first point.
@export var path: Array = [[-31.5, 0, -10.6], [-31.5, 0, -2.6], [-29.5, 0, -0.6], [-20, 0, 0.0], [-15.5, 0, 0.0]]
@export var down := Vector3(-11, 0.05, 0.0)

var rolling := false
var _started := false
var over := false
var _float := HeightsParts.body(&"wood")
var _door := HeightsParts.body(&"wood")
var _curve := Curve3D.new()
var _at := 0.0
var _roll: AudioStreamPlayer3D
var _again := 0.0

func _ready() -> void:
	add_to_group(&"heights_parade")
	for p: Array in path:
		_curve.add_point(Vector3(p[0], p[1], p[2]))
	_float.name = "Float"
	_float.add_child(HeightsParts.part(self, "float"))
	HeightsParts.block(_float, Vector3(3.8, 0.95, 6.6), Vector3(0, 0.52, 0))
	add_child(_float)
	_door.name = "Shutter"
	_door.add_child(HeightsParts.part(self, "shutter"))
	HeightsParts.block(_door, Vector3(5.6, 5.4, 0.16), Vector3(0, 2.7, 0))
	add_child(_door)
	_door.global_position = Vector3(-31.5, 0, -7.05)
	_put(0.0)
	if haldie:
		haldie.riding = true
		haldie.phase_changed.connect(_on_phase)
		haldie.died.connect(func(_e: Enemy) -> void: _finish())
		_seat.call_deferred()
	if Game.flag(&"heights_parade_done"):
		over = true
		_leave_float.call_deferred()

func _leave_float() -> void:
	_put(_curve.get_baked_length())
	_door.position.y = 5.2
	# After a reload he would still be dancing in the shed
	if is_instance_valid(haldie):
		haldie.hide()
		haldie.collision_layer = 0
		haldie.process_mode = Node.PROCESS_MODE_DISABLED

func _seat() -> void:
	if is_instance_valid(haldie) and not over:
		haldie.global_position = _float.to_global(Vector3(0, 1.18, 0))
		haldie.global_rotation.y = _float.global_rotation.y

func _put(at: float) -> void:
	_at = at
	var p := _curve.sample_baked(at, true)
	var ahead := _curve.sample_baked(minf(at + 1.2, _curve.get_baked_length()), true) - _curve.sample_baked(maxf(at - 1.2, 0.0), true)
	_float.global_position = p
	if ahead.length() > 0.1:
		_float.global_rotation.y = atan2(-ahead.x, -ahead.z)

## Rolling, fighting or finished. The cue is crossed many times during the fight.
func begun() -> bool:
	return _started or over

func start() -> void:
	if _started or over:
		return
	_started = true
	Coop.tell(self, &"rolls")
	Story.direct(&"dh_parade")
	_goody_bags()
	_roll = HeightsParts.play(_float, "float_roll", Vector3.UP, 0.0, 1.0, 90.0, true)
	_roll.stream_paused = true
	var t := create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(_door, "position:y", _door.position.y + 5.2, 2.6)
	Sfx.play(&"door_open", _door.global_position, 6.0)
	await t.finished
	var long := _curve.get_baked_length()
	_roll.stream_paused = false
	while _at < long - 0.02:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var d := get_physics_process_delta_time()
		_put(minf(_at + d * 2.7 * clampf(minf(_at + 0.4, long - _at + 0.25), 0.25, 1.0), long))
		_seat()
	_roll.stop()
	Coop.tell(self, &"stands")
	await get_tree().create_timer(0.7, false).timeout
	await haldie.jump_down(down)
	Coop.tell(self, &"down")
	fight.start()
	haldie.alert(Coop.nearest(haldie.global_position).global_position)

## On both machines: his tune, and that he is off the float.
func coop_told(what: StringName, _value: Variant) -> void:
	rolling = what == &"rolls"
	if rolling:
		_again = 2.6
		HeightsParts.play(self, "tannoy", Vector3(6, 6, -8), 2.0, 1.0, 120.0)
	elif what == &"down" and is_instance_valid(haldie):
		haldie.riding = false

## Every spectator gets a bag: rivets, and something for the bruises. Again at every try.
func _goody_bags() -> void:
	var map := get_world_3d().navigation_map
	for player in Coop.players():
		var row := 0.0
		for gift: Array in [[&"rivets", 30], [&"injector", 1]]:
			row += 1.0
			var at := NavigationServer3D.map_get_closest_point(map, player.global_position + Vector3(-2.2, 0, row * 1.4 - 2.1))
			Pickup.drop(self, at + Vector3.UP * 0.6, gift[0], gift[1])
			Fx.burst(&"embers", at + Vector3.UP * 1.2, Vector3.UP, 0.8)

func _on_phase(phase: int) -> void:
	if phase > 1:
		HeightsParts.play(_float, "jingle_slow", Vector3.UP * 3.0, 2.0, 1.0 if phase == 2 else 0.85, 150.0)

func _process(delta: float) -> void:
	# His own tune, over and over, until he gets down
	if rolling:
		_again -= delta
		if _again <= 0.0:
			_again = 5.6
			HeightsParts.play(_float, "jingle", Vector3.UP * 3.0, 2.0, 1.0, 150.0)

func _finish() -> void:
	over = true
	Game.set_flag(&"heights_parade_done")
	won.emit()
