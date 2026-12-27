class_name FeverRig extends Node3D
# Halden's rig, tearing its way towards the heart with nobody aboard. It keeps ahead of the player down the wound and goes
# through the last wall alone. Path is body.BORE, a point a metre.

@export var path: Array = []
@export var lead := 36.0
## Metres along the path where it breaks through.
@export var finish_at := 192.0

signal through

var along := 26.0
var running := false
var gone := false
var _line := PackedVector3Array()
var _speed := 0.0
var _model: MeshInstance3D
var _lamp: SpotLight3D
var _glow: OmniLight3D
var _noise: AudioStreamPlayer3D
var _sparks: GPUParticles3D
var _shake := 0.0
var _told := 0.0

func _ready() -> void:
	for p: Array in path:
		_line.append(Vector3(p[0], p[1], p[2]))
	_model = MeshInstance3D.new()
	_model.mesh = load("res://world/kit/cutter.res")
	_model.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_model.position.y = 0.9
	add_child(_model)
	_lamp = SpotLight3D.new()                 # work lamps on its back, blinding whoever follows
	_lamp.position = Vector3(0, 4.6, 5.8)
	_lamp.rotation_degrees = Vector3(-9, 180, 0)
	_lamp.light_color = Color("ffe2b0")
	_lamp.light_energy = 14.0
	_lamp.spot_range = 44.0
	_lamp.spot_angle = 40.0
	_lamp.light_volumetric_fog_energy = 2.2
	add_child(_lamp)
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 2.4, -6.0)
	_glow.light_color = Color("ff7a2a")
	_glow.omni_range = 18.0
	_glow.light_energy = 6.0
	add_child(_glow)
	if DisplayServer.get_name() != "headless":
		_sparks = WorldEffect._emitter(90, 0.7, Vector3(2.4, 2.4, 0.2), Vector2(0.05, 0.35), WorldEffect._dot(Color("ffb060") * 2.0, true, true, true))
		var m: ParticleProcessMaterial = _sparks.process_material
		m.direction = Vector3(0, 0.3, 1)
		m.spread = 40.0
		m.initial_velocity_min = 6.0
		m.initial_velocity_max = 15.0
		m.gravity = Vector3(0, -14, 0)
		_sparks.position = Vector3(0, 2.8, -5.0)
		add_child(_sparks)
	_noise = FeverSound.loop("rig", self, 2.0, 16.0, &"Sfx")
	_place()
	visible = false
	Coop.tale.readied.connect(_tell_newcomer)

func at(s: float) -> Vector3:
	var k := clampf(s, 0.0, _line.size() - 1.001)
	return _line[int(k)].lerp(_line[int(k) + 1], k - int(k))

## How far down the wound a point is.
func distance(p: Vector3) -> float:
	var best := INF
	var s := 0.0
	for i in _line.size():
		var d := _line[i].distance_squared_to(p)
		if d < best:
			best = d
			s = i
	return s

func start(from := -1.0) -> void:
	if gone or Game.looking:
		return
	running = true
	visible = true
	if from >= 0.0:
		along = maxf(along, from)
	_place()

## Both machines drive it, and the guest's is kept to the host's.
func _say_where(delta: float) -> void:
	_told -= delta
	if _told <= 0.0 and Coop.host and Coop.together():
		_told = 0.25
		Coop.tell(self, &"along", along, true)

## Host: it has broken through before whoever comes now was here.
func _tell_newcomer() -> void:
	if Coop.host and gone and Coop.together():
		Coop.world.tell(self, &"gone", null, false)

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"gone" and Coop.guest and not gone:
		gone = true
		running = false
		visible = false
		if _noise:
			_noise.stop()
		through.emit()
	if what == &"along" and Coop.guest and value is float and is_finite(value) and not gone:
		if not running:
			start(value)                         # the host was there first
		along = value if absf(value - along) > 6.0 else lerpf(along, value, 0.3)

func _place() -> void:
	var here := at(along)
	var ahead := at(along + 3.0)
	global_position = here
	if here.distance_to(ahead) > 0.1:
		look_at(ahead)

func _physics_process(delta: float) -> void:
	if not running or gone:
		return
	var level := Game.level as Level
	if not level or not is_instance_valid(level.player):
		return
	# It keeps ahead of whoever is furthest down
	var ahead := 0.0
	for p in Coop.players():
		ahead = maxf(ahead, distance(p.global_position))
	_say_where(delta)
	var gap := along - ahead
	var want := clampf((lead - gap) * 0.7 + 3.0, 1.2, 9.0)
	_speed = move_toward(_speed, want, 5.0 * delta)
	along += _speed * delta
	_place()
	_model.position = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.03 + Vector3(0, 0.9, 0)
	_model.rotation.z = sin(along * 0.9) * 0.02
	_glow.light_energy = 4.0 + 4.0 * LightFixture._noise(along * 1.3)
	_shake -= delta
	if _shake <= 0.0:
		_shake = 0.5
		Fx.shake(0.16, global_position, 46.0)
	if along >= finish_at:
		gone = true
		running = false
		Fx.shake(0.9, global_position, 90.0)
		Fx.flash(global_position, Color("ffd9a0"), 20.0, 40.0, 1.0)
		Sfx.play(&"rockfall", global_position, 6.0)
		FeverSound.once("wound", self, 4.0, 40.0)
		through.emit()
		var t := create_tween()
		t.tween_property(self, "position", position - global_basis.z * 26.0 + Vector3.DOWN * 9.0, 3.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(self, "rotation:x", rotation.x - 0.5, 3.4).set_ease(Tween.EASE_IN)
		if _noise:
			t.parallel().tween_property(_noise, "volume_db", -30.0, 3.4)
		t.tween_callback(func() -> void:
			visible = false
			if _noise:
				_noise.stop())
