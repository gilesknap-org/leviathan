class_name EngineRhythm extends StaticBody3D
# The iron collar round the wound. Struck with the spanner, or by hand, every nine seconds: three good strokes and she hears it.
# Nine dim lamps round the wound light one by one, so the time can be seen as well as felt.
# With two the strokes go from one to the other, and the third is struck by both in the same breath.

signal struck(count: int)
signal kept

const BAR := 9.0
const EARLY := 1.6
const LATE := 2.2
const STROKES := 3
## Seconds between their two blows on the last stroke.
const BREATH := 1.3

var active := false
var count := 0
var clock := 0.0
## Host, with two: whose blow counted last, and who has begun the last stroke, how long ago.
var _last := -1
var _half := -1
var _since := 0.0
var _lamps: Array[MeshInstance3D] = []
var _glow: Array[StandardMaterial3D] = []
var _touch: Interactable

func _ready() -> void:
	collision_layer = Layers.WORLD | Layers.FRAGILE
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
		_lamps.append(Build.part(self, Build.ball(Vector3.ONE * 0.17, 12), m, Vector3(cos(a) * 2.43, -0.1, -sin(a) * 2.43)))
	_touch = Interactable.new()
	_touch.name = "Touch"
	_touch.verb = "Strike the collar"
	_touch.enabled = false
	_touch.extra_reach = 1.2
	add_child(_touch)
	_touch.global_position = global_position + global_basis.y * 0.9 + Vector3(0, -0.3, 0)    # clear of the lip of the deck, or it never shows
	_touch.used.connect(func(player: Player) -> void:
		if Coop.mine(player) and player.arsenal.current == &"spanner":
			player.arsenal.hands.play_on(&"spanner", &"fire", 0.6)
		strike(player.aim_point(), player))

func begin(strokes := 0, at_clock := 0.0) -> void:
	active = true
	count = strokes
	clock = at_clock
	_last = -1
	_half = -1
	_touch.enabled = true

## It takes both of them.
func in_two() -> bool:
	return Coop.together() and Coop.paired

func take_hit(hit: Hit) -> void:
	if Coop.relay(self, hit):
		return
	strike(hit.position, hit.source as Player)

func strike(at: Vector3, who: Player = null) -> void:
	Fx.burst(&"sparks", at, global_basis.y, 0.8)
	if not active:
		Sfx.play(&"spanner_hit_metal", at, -4.0, 0.8)
		return
	if count > 0 and clock < 0.6:
		return
	var slot := Coop.number(who) if who else 0
	if count == 0 or absf(clock - BAR) <= (EARLY if clock < BAR else LATE):
		if in_two() and count == STROKES - 1:
			# One of the two blows; the other has to follow at once
			if _half < 0 or _half == slot or _since > BREATH:
				_half = slot
				_since = 0.0
				Coop.tell(self, &"half", at)
				return
		elif in_two() and slot == _last:
			Coop.tell(self, &"dull", at)
			return
		_last = slot
		_half = -1
		Coop.tell(self, &"good", [count + 1, at])
		if count >= STROKES:
			kept.emit()
	elif clock > BAR:
		# Lost the thread. The stroke still rings, and the nine are counted from it; whose turn it is stays as it was.
		Coop.tell(self, &"again", at)
	else:
		Coop.tell(self, &"dull", at)

## With two, on both machines.
func coop_told(what: StringName, value: Variant) -> void:
	if what == &"good" and value is Array and value.size() == 2 and value[0] is int and value[1] is Vector3:
		count = value[0]
		clock = 0.0
		_ring(value[1], 1.0)
		if count >= STROKES:
			active = false
			_touch.enabled = false
		struck.emit(count)
	elif not value is Vector3:
		return
	elif what == &"again":
		clock = 0.0
		_ring(value, 0.6)
	elif what == &"half":
		EngineSound.play("strike", self, value, -4.0, 20.0)
		Settings.rumble(0.2, 0.4, 0.1)
	elif what == &"dull":
		EngineSound.play("strike", self, value, -13.0, 10.0)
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
	_since += delta
	for i in 9:
		var lit := count > 0 and clock >= i + 1.0 and clock < BAR + LATE
		var soon := 0.35 + 0.65 * float(i == 8)
		var goal := (0.8 + soon * 1.6) if lit and active else 0.0
		_glow[i].emission_energy_multiplier = lerpf(_glow[i].emission_energy_multiplier, goal, 1.0 - exp(-delta * 4.0))
