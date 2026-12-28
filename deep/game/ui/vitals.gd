class_name Vitals extends Control
# Health, injectors, ammunition and flares: thin, in the corners, gone when nothing changes.

var player: Player
var carried := Carried.new()

var _health_seen := 0.0
var _ammo_seen := 0.0
var _shown_health := 100.0
var _lost := 100.0
var _pulse := 0.0
var _last := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(carried)

func setup(owner_player: Player) -> void:
	player = owner_player
	carried.setup(player)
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
	queue_redraw()

func _draw() -> void:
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
	var load_ := Game.loadout
	for i in Loadout.MAX_INJECTORS:
		var x := at.x + i * 17.0
		var have := i < load_.injectors
		draw_rect(Rect2(x, at.y + 10, 12, 6), Color(Look.AMBER, a) if have else Color(1, 1, 1, 0.14 * a))
	if load_.amber > 0:
		draw_string(Look.font(&"SemiBold"), at + Vector2(66, 20), "◆ %d" % load_.amber, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Color("ff6a3a"), a * 0.9))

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
	for i in Game.loadout.flares:
		draw_rect(Rect2(at.x - 5 - i * 9.0, at.y - 72, 4, 14), Color(Color("ff6a3c"), a * 0.95))

func _text(face: Font, at: Vector2, text: String, points: int, color: Color) -> void:
	draw_string(face, at + Vector2(1, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(0, 0, 0, color.a * 0.6))
	draw_string(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
