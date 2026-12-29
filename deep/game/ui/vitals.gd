class_name Vitals extends Control
# Health, injectors, ammunition and flares: thin, in the corners, gone when nothing changes. Injectors and flares have a drawing, a number
# and their button, and are also there for as long as anything is carried for a purpose, and when the player asks for the objective.

## A drawing beside those of Carried is this big, and what comes after it begins so far on.
const SMALL := 0.85
const WIDE := 25.0
const POINTS := 20
const ASKED := 5.0
## How long one that has just changed stands out.
const NEWS := 1.6

var player: Player
var carried := Carried.new()
var injector_key := Glyph.new(&"heal", 20.0)
var flare_key := Glyph.new(&"flare", 20.0)

var _health_seen := 0.0
var _ammo_seen := 0.0
var _shown_health := 100.0
var _lost := 100.0
var _pulse := 0.0
# How all of it looked when it was last drawn.
var _last := []
# While both are there without the rest of their corner.
var _asked := 0.0
var _count := {}
var _lit := {injectors = 0.0, flares = 0.0}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(carried)
	add_child(injector_key)
	add_child(flare_key)

func _ready() -> void:
	Settings.changed.connect(_draw_anew.unbind(1))
	Settings.device_changed.connect(_draw_anew)
	get_viewport().size_changed.connect(_draw_anew)

func _draw_anew() -> void:
	_last = []

func setup(owner_player: Player) -> void:
	player = owner_player
	carried.setup(player)
	player.sensed.connect(func(_p: Vector3, _d: float) -> void: _asked = ASKED)
	_shown_health = player.health
	_lost = player.health
	player.health_changed.connect(func(_v: float) -> void: _health_seen = 5.0)
	player.arsenal.weapon_changed.connect(func(_id: StringName) -> void: _ammo_seen = 4.0)
	player.arsenal.fired.connect(func(_id: StringName) -> void: _ammo_seen = 4.0)
	player.arsenal.dry.connect(func() -> void: _pulse = 1.0)
	Game.loadout.changed.connect(_on_loadout)

func _exit_tree() -> void:
	if Game.loadout.changed.is_connected(_on_loadout):
		Game.loadout.changed.disconnect(_on_loadout)

func _on_loadout() -> void:
	_ammo_seen = 4.0
	_health_seen = maxf(_health_seen, 3.0)

func _process(delta: float) -> void:
	if not player:
		return
	_pulse = maxf(_pulse - delta * 2.0, 0.0)
	var busy := Game.in_combat() or player.arsenal.reloading() or player.arsenal.wheel_open
	_ammo_seen = 3.0 if busy else maxf(_ammo_seen - delta, 0.0)
	_health_seen = 3.0 if busy or player.health < 60.0 else maxf(_health_seen - delta, 0.0)
	_shown_health = player.health
	_lost = move_toward(_lost, _shown_health, delta * 32.0) if _lost > _shown_health else _shown_health
	_asked = maxf(_asked - delta, 0.0)
	_mind(&"injectors", &"had_injector", delta)
	_mind(&"flares", &"had_flare", delta)
	# Most of the time nothing moves here
	var now := _looks()
	if now != _last:
		_last = now
		queue_redraw()

## Everything that _draw goes by, but for settings and the window.
func _looks() -> Array:
	if not player.alive:
		return [false]
	var arsenal := player.arsenal
	var load_ := Game.loadout
	return [clampf(_health_seen, 0.0, 1.0), clampf(_ammo_seen, 0.0, 1.0), _with(), _shown_health, _lost, _pulse, _lit.injectors, _lit.flares,
		load_.injectors, load_.flares, load_.amber, load_.known.size(), arsenal.data, arsenal.loaded() if arsenal.data else 0,
		arsenal.reserve() if arsenal.data else 0, arsenal.venting > 0.0, Time.get_ticks_msec() if _shown_health < 30.0 else 0]

## How strong injectors and flares are by themselves: as what is carried, or because the player asked.
func _with() -> float:
	return maxf(clampf(_asked, 0.0, 1.0), carried.strength())

func _mind(what: StringName, had: StringName, delta: float) -> void:
	var now: int = Game.loadout.get(what)
	if now != _count.get(what, now):
		_lit[what] = 1.0
	_count[what] = now
	_lit[what] = maxf(_lit[what] - delta / NEWS, 0.0)
	if now > 0:
		Game.loadout.learn([had])

func _draw() -> void:
	injector_key.modulate.a = 0.0
	flare_key.modulate.a = 0.0
	if not player or not player.alive:
		return
	var h := clampf(_health_seen, 0.0, 1.0)
	var a := clampf(_ammo_seen, 0.0, 1.0)
	# Each corner grows out of itself.
	var big := Settings.num(&"hud_size")
	if h > 0.0:
		draw_set_transform(Vector2(64, size.y - 66), 0.0, Vector2.ONE * big)
		_health(Vector2.ZERO, h)
	if a > 0.0 and player.arsenal.data:
		draw_set_transform(Vector2(size.x - 64, size.y - 66), 0.0, Vector2.ONE * big)
		_ammo(Vector2.ZERO, a)
	var with := _with()
	var load_ := Game.loadout
	if load_.knows(&"had_flare"):
		_kit(&"flare", load_.flares, _lit.flares, flare_key, Vector2(size.x - 64, size.y - 66 - 50 * big), big, maxf(a, with), true)
	var wide := 0.0
	if load_.knows(&"had_injector"):
		wide = _kit(&"injector", load_.injectors, _lit.injectors, injector_key, Vector2(64, size.y - 66 + 29 * big), big, maxf(h, with), false)
	if h > 0.0 and load_.amber > 0:
		draw_set_transform(Vector2(64, size.y - 66), 0.0, Vector2.ONE * big)
		draw_string(Look.font(&"SemiBold"), Vector2(maxf(66.0, wide + 16.0), 23), "◆ %d" % load_.amber, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Color("ff6a3a"), h * 0.9))

## A drawing, how many there are and the button, from `at` to the right, or up to it from the left. Returns how wide it is at size 1.
func _kit(id: StringName, count: int, lit: float, key: Glyph, at: Vector2, big: float, a: float, from_right: bool) -> float:
	var face := Look.font(&"SemiBold")
	var text := str(count)
	var after := WIDE + face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, POINTS).x + 8.0
	var has_key := key.code() != null
	var wide := after + (key.custom_minimum_size.x if has_key else -8.0)
	if a <= 0.0:
		return wide
	if from_right:
		at.x -= wide * big
	# None left: there, but no more than that
	var strong := a if count > 0 else a * 0.4
	Carried.paint(self, {id = id}, [Carried.HELD], at, big * SMALL, strong, [lit])
	draw_set_transform(at, 0.0, Vector2.ONE * big)
	_text(face, Vector2(WIDE, -4), text, POINTS, Color(Look.BONE.lerp(Look.AMBER, lit), strong))
	key.size = key.custom_minimum_size
	key.scale = Vector2.ONE * big
	key.position = at + Vector2(after, -21) * big
	key.modulate.a = strong * 0.65 if has_key else 0.0
	return wide

func _health(at: Vector2, a: float) -> void:
	# A strip of gauge ticks, like a pressure scale.
	var low := _shown_health < 30.0
	var throb := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.009) if low else 1.0
	var full := Look.RED if low else Look.BONE
	for i in 40:
		var value := (i + 0.5) * 2.5
		var tall := 20.0 if i % 10 == 0 else 14.0
		var x := at.x + i * 6.0
		var color := Color(1, 1, 1, 0.13 * a)
		if value <= _shown_health:
			color = Color(full, a * throb)
		elif value <= _lost:
			color = Color(Look.AMBER, a)
		draw_rect(Rect2(x, at.y - tall + 1, 4, tall), Color(0, 0, 0, 0.35 * a))
		draw_rect(Rect2(x, at.y - tall, 3, tall), color)

func _ammo(at: Vector2, a: float) -> void:
	var arsenal := player.arsenal
	var data := arsenal.data
	var heavy := Look.font(&"SemiBold")
	var light := Look.font(&"Regular")
	if data.kind == WeaponData.Kind.GUN:
		var loaded := arsenal.loaded()
		var dry := loaded <= data.magazine / 4
		var color := Color(Look.RED if loaded == 0 else (Look.AMBER if dry else Look.BONE), a)
		var text := str(loaded)
		var wide := heavy.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
		var rest := str(arsenal.reserve())
		var rest_wide := light.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x := at.x - rest_wide
		_text(light, Vector2(x, at.y), rest, 24, Color(Look.RED.lerp(Look.BONE, 0.0 if arsenal.reserve() == 0 else 1.0), a * (0.7 + _pulse * 0.3)))
		_text(heavy, Vector2(x - wide - 12, at.y), text, 52, color)
		# One mark per round, spent ones hollow.
		var step := minf(10.0, 180.0 / data.magazine)
		for i in data.magazine:
			var mark := Rect2(at.x - (i + 1) * step, at.y + 11, step - 3.0, 5)
			draw_rect(mark, Color(Look.BONE, a * 0.9) if i < loaded else Color(1, 1, 1, 0.14 * a))
	elif data.kind == WeaponData.Kind.BEAM and arsenal.venting > 0.0:
		_text(heavy, at - Vector2(heavy.get_string_size("VENTING", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 0), "VENTING", 24, Color(Look.RED, a))

func _text(face: Font, at: Vector2, text: String, points: int, color: Color) -> void:
	draw_string(face, at + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(0, 0, 0, color.a * 0.6))
	draw_string(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
