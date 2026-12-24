extends Node
# Adaptive music: res://audio/music/<theme>_<state>.ogg, crossfaded. All states of a theme are
# started together, so layers stay in time. Combat is entered and left automatically.

const DIR := "res://audio/music/"
const STATES: Array[StringName] = [&"calm", &"tense", &"combat"]
const FADE := {silence = 4.0, calm = 4.0, tense = 2.5, combat = 1.5}
## Which recordings serve a theme, best first. The first one that exists is used.
const THEMES := {
	l1 = ["station"], l2 = ["workings", "mine", "station"], l3 = ["cisterns", "cistern", "workings", "station"],
	l4 = ["fever", "body", "cisterns", "station"], l5 = ["heart", "fever", "station"], title = ["station"],
}
## Seconds of peace before combat music gives way.
const LINGER := 6.0

var theme := &""
var state := &"silence"
var _base := &"silence"
var _players := {}
var _ambience: AudioStreamPlayer
var _ambience_name := &""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	var want := _base
	if theme and Game.calm_for() < LINGER and is_instance_valid(Game.level):
		want = &"combat" if Game.in_combat() or state == &"combat" else _base
	state = want
	for id: StringName in _players:
		var p: AudioStreamPlayer = _players[id]
		var target := 1.0 if id == state else 0.0
		var now := db_to_linear(p.volume_db)
		var fade: float = FADE.get(String(state), 2.0)
		p.volume_db = linear_to_db(clampf(move_toward(now, target, delta / fade), 0.0001, 1.0))

func set_theme(id: StringName) -> void:
	if id == theme:
		return
	theme = id
	var source := _source(id)
	for p: AudioStreamPlayer in _players.values():
		create_tween().tween_property(p, "volume_db", -80.0, 1.5)
		get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	_players.clear()
	for s in STATES:
		var path := "%s%s_%s.ogg" % [DIR, source, s]
		if not ResourceLoader.exists(path):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.looped(load(path))
		p.bus = &"Music"
		p.volume_db = -80.0
		add_child(p)
		p.play()
		_players[s] = p

func _source(id: StringName) -> String:
	for name: String in [String(id)] + THEMES.get(String(id), []):
		if ResourceLoader.exists("%s%s_calm.ogg" % [DIR, name]):
			return name
	return id

## The state to rest in: &"silence", &"calm", &"tense" or &"combat".
func set_state(id: StringName) -> void:
	_base = id

func set_ambience(id: StringName) -> void:
	if id == _ambience_name:
		return
	_ambience_name = id
	if _ambience:
		var old := _ambience
		create_tween().tween_property(old, "volume_db", -60.0, 3.0)
		get_tree().create_timer(3.1).timeout.connect(old.queue_free)
		_ambience = null
	var stream := Sfx.pick(id) if id else null
	if not stream:
		return
	_ambience = AudioStreamPlayer.new()
	_ambience.stream = Sfx.looped(stream)
	_ambience.bus = &"Ambience"
	_ambience.volume_db = -60.0
	add_child(_ambience)
	_ambience.play()
	create_tween().tween_property(_ambience, "volume_db", Sfx.level(id), 3.0)

## Duck music and ambience under speech.
func duck(on: bool) -> void:
	var level: float = Settings.num(&"volume_music")
	var bus := AudioServer.get_bus_index(&"Music")
	var target := level * level * (0.45 if on else 1.0)
	create_tween().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_linear(bus, v),
		AudioServer.get_bus_volume_linear(bus), target, 0.5)
