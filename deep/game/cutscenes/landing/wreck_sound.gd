extends Node
# Local voices die with the stage even on skip. Leave the player's health filter alone.
var _filter := AudioEffectLowPassFilter.new()
var _filtered := false
var _heard := {}
var _wash: AudioStreamPlayer
var _roar: AudioStreamPlayer

const ALL: Array[StringName] = [&"bandstand_creak", &"drip", &"land", &"low_health", &"metal_groan", &"rivet_impact_metal", &"rockfall", &"ship_bell",
	&"spanner_hit_metal", &"step_water", &"step_water_run", &"thump_far", &"waterfall_loop"]
## These go on until finish(): the roar and the heartbeat last into the waking.
const ON: Array[StringName] = [&"low_health", &"waterfall_loop"]

## Read from the disk while the scene is made, not in the frame they are heard.
func _init() -> void:
	for sound in ALL:
		Sfx.variants(sound)

## While the scene draws a moment beforehand, nothing is to be heard of it.
var silent := false

func cue(t: float, start: float, sound: StringName, db: float, pitch := 1.0, offset := 0.0) -> AudioStreamPlayer:
	if silent or t < start or _heard.has(start):
		return null
	_heard[start] = true
	var stream := Sfx.pick(sound)
	if not stream or t - start > 0.2:
		return null
	var voice := AudioStreamPlayer.new()
	voice.stream = Sfx.looped(stream) if sound in ON else stream
	voice.bus = &"Sfx"
	voice.pitch_scale = pitch
	voice.volume_db = Sfx.level(sound) + db
	add_child(voice)
	voice.play(offset)
	return voice

## It comes up out of a held breath (HelmSound has the hush), leaves the shout its room, breaks over her, and goes on to the jetty.
func wave(t: float) -> void:
	# The stroke the levels know, deeper and further off, with the shudder of the jetty lamps (LandingIsland.STROKE)
	cue(t, LandingIsland.STROKE, &"thump_far", -8.0, 0.72)
	if silent or t < -1.3:
		return
	if not _roar and t < 2.0:
		_roar = cue(t, t, &"waterfall_loop", 0.0, 0.5)
	if _roar:
		var up := pow(smoothstep(-1.3, 0.75, t), 1.6)
		_roar.volume_db = Sfx.level(&"waterfall_loop") - 34.0 + 34.0 * up + 3.0 * smoothstep(0.6, 0.9, t) - 8.0 * smoothstep(1.2, 2.6, t)
		_roar.pitch_scale = lerpf(0.42, 0.74, up)
	cue(t, 0.06, &"metal_groan", -8.0, 0.9)
	cue(t, 0.74, &"rockfall", -5.0, 0.62)
	cue(t, 0.80, &"step_water_run", 1.0, 0.5)
	cue(t, 0.95, &"step_water_run", -2.0, 0.72)

func underwater(t: float) -> void:
	if t < 2.8:
		_filter.cutoff_hz = lerpf(800.0, 20000.0, pow(smoothstep(-1.4, 2.8, t), 3.0))
		if not _filtered:
			AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Sfx"), _filter)
			_filtered = true
	else:
		_clear()
	if not _wash and t < 1.8:
		_wash = cue(t, t, &"waterfall_loop", -2.0, 0.65)
	if _wash:
		_wash.volume_db = Sfx.level(&"waterfall_loop") - 2.0 - 48.0 * smoothstep(-2.45, 1.8, t)
		if t >= 1.8:
			_wash.stop()
	# The bell tail filters through first. No hammer attack.
	cue(t, -2.95, &"ship_bell", -7.0, 1.22, 0.28)
	cue(t, -2.4, &"low_health", -1.0)
	cue(t, -0.62, &"step_water_run", -4.0, 0.82)
	cue(t, 0.24, &"drip", 3.0)
	cue(t, 1.36, &"step_water", -2.0, 0.92)
	cue(t, 1.83, &"drip", 0.0)
	cue(t, 2.14, &"bandstand_creak", -9.0, 0.88)
	cue(t, 4.89, &"land", -6.0, 0.86)
	cue(t, 5.35, &"step_water", -7.0)

func _clear() -> void:
	if _filtered:
		var bus := AudioServer.get_bus_index(&"Sfx")
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) == _filter:
				AudioServer.remove_bus_effect(bus, i)
				break
		_filtered = false

func finish() -> void:
	_clear()
	for voice: AudioStreamPlayer in get_children():
		voice.stop()

func _exit_tree() -> void:
	_clear()
