class_name EngineChime extends Node3D
# Seven pieces of iron that ring at seven heights, in the order of every instrument of hers, with the same gap where a note is missing. Struck with the spanner or by hand. Each carries its own mark.
# `spots` places them, x y z for each, in this node's own space; a player stands on its +Z side.

signal struck(note: StringName)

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
	for i in EngineVoice.NOTES.size():
		var note := EngineVoice.NOTES[i]
		var at := Vector3(spots[i * 3], spots[i * 3 + 1], spots[i * 3 + 2]) if spots.size() >= 21 else place_of(note)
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
		m.albedo_color = Phrases.color(note).darkened(0.35)
		m.emission_enabled = true
		m.emission = Phrases.color(note)
		m.emission_energy_multiplier = 0.1
		_glow.append(m)
		var sign_ := EngineVoice.mark(note, 0.20, m)
		bar.add_child(sign_)
		sign_.position.z = 0.075
		_bars.append(bar)
		bar.touch.enabled = enabled

## As VanceInstrument.place_of, on a wider frame. dress.py hangs the strings to match.
static func place_of(note: StringName) -> Vector3:
	return Vector3((Phrases.SCALE.find(note) - 3.5) * 0.29, 0.82 + Phrases.height(note) * 0.78, 0.0)

func strike(step: int, by_hand := false) -> void:
	if Time.get_ticks_msec() < _ready_at:
		return
	_ready_at = Time.get_ticks_msec() + 130
	EngineVoice.struck(EngineVoice.NOTES[step], self, _bars[step].global_position, not brass)
	light(step, 1.0)
	Settings.rumble(0.15, 0.4, 0.1)
	if by_hand:
		var arsenal: Arsenal = (Game.level as Level).player.arsenal
		if arsenal.current == &"spanner":
			arsenal.hands.play_on(&"spanner", &"fire", 0.6)
	if enabled:
		struck.emit(EngineVoice.NOTES[step])

## She sounds this one: the iron trembles by itself.
func answer(note: StringName, volume: float) -> void:
	var step := EngineVoice.NOTES.find(note)
	EngineVoice.hers(note, _bars[step].global_position, volume)
	light(step, 0.9)
	var t := create_tween()
	for k in 5:
		t.tween_property(_bars[step], "rotation:z", (0.05 - k * 0.01) * (1.0 if k % 2 else -1.0), 0.07)
	t.tween_property(_bars[step], "rotation:z", 0.0, 0.1)

func light(step: int, amount: float) -> void:
	_light[step] = amount

## The one to strike next, for whoever would like to be shown. &"" for none.
func hint(note: StringName) -> void:
	_hint = EngineVoice.NOTES.find(note)

func _process(delta: float) -> void:
	for i in 7:
		_light[i] = move_toward(_light[i], 0.0, delta * 0.6)
		var soft := 0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.004) if i == _hint else 0.0
		_glow[i].emission_energy_multiplier = 0.1 + 4.0 * maxf(_light[i], soft)
