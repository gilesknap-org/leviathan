class_name EngineChime extends Node3D
# Seven pieces of iron that ring at seven heights. Struck with the spanner or by hand. Each carries its own mark.
# `spots` places them, x y z for each, in this node's own space; a player stands on its +Z side.

signal struck(step: int)

@export var spots: Array = []
## brass (Dr Vance's own instrument) or iron (what is left of the collar)
@export var brass := false
@export var enabled := true:
	set(on):
		enabled = on
		for bar in _bars:
			(bar as EngineLug).touch.enabled = on

var _glow: Array[StandardMaterial3D] = []
var _bars: Array[Node3D] = []
var _light: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _hint := -1
var _ready_at := 0

func _ready() -> void:
	var body: Material = load("res://world/materials/%s.tres" % ("brass" if brass else "steel_dark"))
	for i in 7:
		var at := Vector3(spots[i * 3], spots[i * 3 + 1], spots[i * 3 + 2]) if spots.size() >= 21 else Vector3((i - 3) * 0.32, 0.82 + i * 0.13, 0.0)
		var bar := EngineLug.new()
		bar.step = i
		bar.chime = self
		bar.name = "Lug%d" % i
		add_child(bar)
		bar.position = at
		# The longer the iron, the lower it speaks
		var long := 0.62 - i * 0.062
		var rod := CylinderMesh.new()
		rod.top_radius = 0.052
		rod.bottom_radius = 0.052
		rod.height = long
		rod.radial_segments = 14
		Build.part(bar, rod, body, Vector3(0, 0.12 - long * 0.5, 0))
		var plate := CylinderMesh.new()
		plate.top_radius = 0.155
		plate.bottom_radius = 0.155
		plate.height = 0.035
		plate.radial_segments = 24
		Build.part(bar, plate, body, Vector3(0, 0, 0.05)).rotation.x = PI / 2.0
		var m := StandardMaterial3D.new()
		m.albedo_color = EngineVoice.TINT[i].darkened(0.35)
		m.emission_enabled = true
		m.emission = EngineVoice.TINT[i]
		m.emission_energy_multiplier = 0.1
		_glow.append(m)
		var sign_ := EngineVoice.mark(i, 0.20, m)
		bar.add_child(sign_)
		sign_.position.z = 0.075
		_bars.append(bar)
		bar.touch.enabled = enabled

func strike(step: int, by_hand := false) -> void:
	if Time.get_ticks_msec() < _ready_at:
		return
	_ready_at = Time.get_ticks_msec() + 130
	EngineVoice.iron(step, self, _bars[step].global_position)
	light(step, 1.0)
	Settings.rumble(0.15, 0.4, 0.1)
	if by_hand:
		var arsenal: Arsenal = (Game.level as Level).player.arsenal
		if arsenal.current == &"spanner":
			arsenal.hands.play_on(&"spanner", &"fire", 0.6)
	if enabled:
		struck.emit(step)

## She sounds this one: the iron trembles by itself.
func answer(step: int, volume: float) -> void:
	EngineVoice.hers(step, self, _bars[step].global_position, volume)
	light(step, 0.9)
	var t := create_tween()
	for k in 5:
		t.tween_property(_bars[step], "rotation:z", (0.05 - k * 0.01) * (1.0 if k % 2 else -1.0), 0.07)
	t.tween_property(_bars[step], "rotation:z", 0.0, 0.1)

func light(step: int, amount: float) -> void:
	_light[step] = amount

## The one to strike next, for whoever would like to be shown. -1 for none.
func hint(step: int) -> void:
	_hint = step

func _process(delta: float) -> void:
	for i in 7:
		_light[i] = move_toward(_light[i], 0.0, delta * 0.6)
		var soft := 0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.004) if i == _hint else 0.0
		_glow[i].emission_energy_multiplier = 0.1 + 4.0 * maxf(_light[i], soft)
