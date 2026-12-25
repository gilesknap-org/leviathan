extends Node
# Adaptive music: res://audio/music/<theme>_<state>.ogg, crossfaded. All states of a theme are
# started together, so layers stay in time. Combat is entered and left automatically.

const DIR := "res://audio/music/"
const STATES: Array[StringName] = [&"calm", &"tense", &"combat"]
const FADE := {silence = 4.0, calm = 4.0, tense = 2.5, combat = 1.5}
## Which recordings serve a theme, best first. The first one that exists is used.
const THEMES := {
	l1 = ["station"], l2 = ["workings"], l3 = ["cisterns"], l4 = ["fever"], l5 = ["engine"],
}
## Pieces that end instead of going round.
const ONCE := ["reveal", "ending"]
## The thump falls on a bar line of every theme when it comes at this interval.
const BAR := 9.0
## Seconds of peace before combat music gives way.
const LINGER := 6.0

var theme := &""
var state := &"silence"
var _level_theme := &""
var _base := &"silence"
var _players := {}
var _ambience: AudioStreamPlayer
var _ambience_name := &""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.boss_changed.connect(_on_boss)

func _on_boss(boss: Node) -> void:
	if boss:
		var own := StringName("boss_%s" % boss.id)
		if theme != own and ResourceLoader.exists("%s%s.ogg" % [DIR, own]):
			_level_theme = theme
			set_theme(own)
	elif _level_theme:
		var back := _level_theme
		_level_theme = &""
		var player := get_tree().get_first_node_in_group(&"player") as Player
		if player and player.alive and not Game.is_busy():
			sting(&"victory_sting")
		if theme.begins_with("boss_"):
			set_theme(back)

## A short piece over everything: &"death_sting", &"victory_sting".
func sting(id: StringName) -> void:
	var path := "%s%s.ogg" % [DIR, id]
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.bus = &"Music"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

## Seconds since the last thump, or 0 where there is none to follow.
func _phase() -> float:
	var world := WorldFx.current
	return world.since if world and world.beating and is_equal_approx(world.interval, BAR) else 0.0

## Follow the thump if the level moved it. The jump is hidden under the thump itself.
func _on_beat(_strength: float) -> void:
	if not is_equal_approx(WorldFx.current.interval, BAR):
		return
	for p: AudioStreamPlayer in _players.values():
		var at := p.get_playback_position()
		if p.playing and absf(wrapf(at, -BAR * 0.5, BAR * 0.5)) > 0.12:
			p.seek(roundf(at / BAR) * BAR)

func _process(delta: float) -> void:
	if WorldFx.current and not WorldFx.current.beat.is_connected(_on_beat):
		WorldFx.current.beat.connect(_on_beat)
	var want := _base
	if theme and Game.calm_for() < LINGER and is_instance_valid(Game.level):
		want = &"combat" if Game.in_combat() or state == &"combat" else _base
	state = want
	var heard := stem(state, _players.keys())
	for id: StringName in _players:
		var p: AudioStreamPlayer = _players[id]
		var target := 1.0 if id == heard else 0.0
		var now := db_to_linear(p.volume_db)
		var fade: float = FADE.get(String(state), 2.0)
		p.volume_db = linear_to_db(clampf(move_toward(now, target, delta / fade), 0.0001, 1.0))

## Which of the recordings a theme has serves a state. Peaceful places lack the fierce ones, so
## the next one down stands in.
static func stem(wanted: StringName, have: Array) -> StringName:
	if wanted == &"silence":
		return &""
	if &"whole" in have:
		return &"whole"
	for i in range(STATES.find(wanted), -1, -1):
		if STATES[i] in have:
			return STATES[i]
	return &""

func set_theme(id: StringName) -> void:
	if id == theme:
		return
	theme = id
	var source := _source(id)
	for p: AudioStreamPlayer in _players.values():
		create_tween().tween_property(p, "volume_db", -80.0, 1.5)
		get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	_players.clear()
	if not ResourceLoader.exists("%s%s_calm.ogg" % [DIR, source]):
		_start(&"whole", "%s%s.ogg" % [DIR, source])
		return
	for s in STATES:
		var path := "%s%s_%s.ogg" % [DIR, source, s]
		_start(s, path)

func _start(id: StringName, path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	var once := path.get_file().get_basename() in ONCE
	p.stream = load(path) if once else Sfx.looped(load(path))
	p.bus = &"Music"
	p.volume_db = -80.0
	add_child(p)
	p.play(0.0 if once else _phase())
	_players[id] = p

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
