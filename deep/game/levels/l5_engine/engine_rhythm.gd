class_name EngineRhythm extends StaticBody3D
# The iron collar round the wound. Struck with the spanner, or by hand, every nine seconds: three good strokes and she hears it.
# Nine dim lamps round the wound light one by one, so the time can be seen as well as felt.

signal struck(count: int)
signal kept

const BAR := 9.0
const EARLY := 1.6
const LATE := 2.2
const STROKES := 3

var active := false
var count := 0
var clock := 0.0
var _lamps: Array[MeshInstance3D] = []
var _glow: Array[StandardMaterial3D] = []
var _touch: Interactable

func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"metal")
	var shape := CollisionShape3D.new()
	var ball := CylinderShape3D.new()
	ball.radius = 2.45
	ball.height = 1.1
	shape.shape = ball
	add_child(shape)
	for i in 9:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("20090a")
		m.emission_enabled = true
		m.emission = Color("ffb070")
		m.emission_energy_multiplier = 0.0
		m.roughness = 0.25
		var a := deg_to_rad(90.0 - i * 40.0)
		_glow.append(m)
		_lamps.append(Build.part(self, Build.ball(Vector3.ONE * 0.17, 12), m, Vector3(cos(a) * 2.85, -0.1, -sin(a) * 2.85)))
	_touch = Interactable.new()
	_touch.verb = "Strike the collar"
	_touch.enabled = false
	_touch.extra_reach = 1.2
	add_child(_touch)
	_touch.global_position = global_position + global_basis.y * 0.9 + Vector3(0, -0.3, 0)    # clear of the lip of the deck, or it never shows
	_touch.used.connect(func(player: Player) -> void:
		if player.arsenal.current == &"spanner":
			player.arsenal.hands.play_on(&"spanner", &"fire", 0.6)
		strike(player.aim_point()))

func begin() -> void:
	active = true
	count = 0
	clock = 0.0
	_touch.enabled = true

func take_hit(hit: Hit) -> void:
	strike(hit.position)

func strike(at: Vector3) -> void:
	Fx.burst(&"sparks", at, global_basis.y, 0.8)
	if not active:
		Sfx.play(&"spanner_hit_metal", at, -4.0, 0.8)
		return
	if count > 0 and clock < 0.6:
		return
	if count == 0 or absf(clock - BAR) <= (EARLY if clock < BAR else LATE):
		count += 1
		clock = 0.0
		_ring(at, 1.0)
		struck.emit(count)
		if count >= STROKES:
			active = false
			_touch.enabled = false
			kept.emit()
	elif clock > BAR:
		# Lost the thread. The stroke still rings, and counting starts from it.
		clock = 0.0
		_ring(at, 0.6)
	else:
		EngineSound.play("strike", self, at, -13.0, 10.0)
		Settings.rumble(0.1, 0.1, 0.08)

func _ring(at: Vector3, force: float) -> void:
	EngineSound.play("strike", self, at, 1.0 if force >= 1.0 else -4.0, 26.0)
	Settings.rumble(0.35, 0.8 * force, 0.16)
	Fx.shake(0.14 * force)
	for m in _glow:
		m.emission_energy_multiplier = 3.5 * force

func _process(delta: float) -> void:
	if not active and count == 0:
		return
	clock += delta
	for i in 9:
		var lit := count > 0 and clock >= i + 1.0 and clock < BAR + LATE
		var soon := 0.35 + 0.65 * float(i == 8)
		var goal := (0.8 + soon * 1.6) if lit and active else 0.0
		_glow[i].emission_energy_multiplier = lerpf(_glow[i].emission_energy_multiplier, goal, 1.0 - exp(-delta * 4.0))
