class_name Arsenal extends Node
# Marlow's weapons: selection, firing, reloading, quick actions. What each kind of weapon does
# lives in Gun, Beam, Spanner, FlareThrower and Grapple.

signal weapon_changed(id: StringName)
signal fired(id: StringName)
signal reloaded
signal wheel_toggled(open: bool)
signal dry

const SLOTS: Array[StringName] = [&"spanner", &"rivet_gun", &"breacher", &"arc_lance"]
const WHEEL_DELAY := 0.17

var player: Player
var current := &""
var data: WeaponData
var aiming := false
var aim_amount := 0.0
## The same a tick ago, for frames in between.
var aim_was := 0.0
var heat := 0.0
var venting := 0.0
var bloom := 0.0
var wheel_open := false
var wheel_index := 0

var hands := WeaponHands.new()
var gun := Gun.new()
var beam := Beam.new()
var spanner := Spanner.new()
var flares := FlareThrower.new()
var grapple := Grapple.new()

var _datas := {}
var _effects := {}
var _cool := 0.0
var _trigger := 0.0
var _busy := 0.0
var _reload := -1.0
var _reload_sound: Node
var _stage := 0
var _reload_buffer := 0.0
var _next := &""
var _wheel_held := -1.0
var _wheel_aim := Vector2.ZERO
var _aim_latch := false
var _last := &""

func setup(owner_player: Player) -> void:
	player = owner_player
	player.view.hands.add_child(hands)
	hands.setup(player)
	for part: Node in [gun, beam, spanner, flares, grapple]:
		add_child(part)
		part.setup(self)
	refresh()
	Game.loadout.changed.connect(refresh)
	var start := Game.loadout.current
	if start not in owned():
		start = owned().back() if owned() else &""
	if start:
		_equip(start)

func _exit_tree() -> void:
	if Game.loadout.changed.is_connected(refresh):
		Game.loadout.changed.disconnect(refresh)
	if wheel_open:
		Fx.slow_motion(1.0)

func refresh() -> void:
	for id in WeaponData.ALL:
		var bought: Array = Game.loadout.upgrades.get(id, [])
		var base := WeaponData.load_id(id)
		_datas[id] = base.upgraded(bought)
		_effects[id] = base.effects(bought)
	if current:
		data = _datas[current]

func info(id: StringName) -> WeaponData:
	return _datas[id]

func has_effect(id: StringName, effect: StringName) -> bool:
	return effect in _effects.get(id, [])

func owned() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in SLOTS:
		if Game.loadout.has_weapon(id):
			out.append(id)
	return out

## Has the rivet gun and nothing left to put in either gun.
static func spent(of: Loadout) -> bool:
	var left := 0
	for id: StringName in [&"rivet_gun", &"breacher"]:
		left += int(of.loaded.get(id, 0)) + int(of.reserve.get(WeaponData.load_id(id).ammo, 0))
	return of.has_weapon(&"rivet_gun") and left == 0

func loaded(id := current) -> int:
	return int(Game.loadout.loaded.get(id, 0))

func reserve(id := current) -> int:
	return int(Game.loadout.reserve.get(info(id).ammo, 0)) if id else 0

# ---- questions other parts ask -----------------------------------------

func allows_sprint() -> bool:
	return not aiming and _cool <= 0.0 and _trigger <= 0.0 and not beam.active and not wheel_open

func reloading() -> bool:
	return _reload >= 0.0

## 0..1 through the reload.
func reload_progress() -> float:
	return clampf(_reload / data.reload_time, 0.0, 1.0) if reloading() else 0.0

## The current cone half-angle in degrees; the crosshair shows it.
func spread() -> float:
	if not data:
		return 0.0
	var moving := clampf(Vector2(player.velocity.x, player.velocity.z).length() / PlayerMotor.SPRINT, 0.0, 1.0)
	var out := lerpf(data.spread, data.spread_aim, aim_amount) + data.spread_move * moving * (1.0 - 0.6 * aim_amount) + bloom
	if not player.motor.on_ground:
		out += 1.2
	elif player.motor.crouched:
		out *= 0.75
	return out

func winch_speed() -> float:
	return 14.0 * info(&"grapple").force / 10.0

# ---- per tick ----------------------------------------------------------

func tick(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_busy = maxf(_busy - delta, 0.0)
	_trigger = maxf(_trigger - delta, 0.0)
	_reload_buffer = maxf(_reload_buffer - delta, 0.0)
	bloom = maxf(bloom - (data.bloom_recovery if data else 6.0) * delta * maxf(bloom, 0.3), 0.0)
	_cool_heat(delta)
	if player.controlled:
		_read_wheel(delta)
		if not wheel_open and not player.just_back():
			_read_buttons()
	_aim(delta)
	_advance_reload(delta)
	if _next and _busy <= 0.0:
		_equip(_next)
	for part: Node in [beam, spanner, grapple]:
		part.tick(delta)
	if data and data.kind == WeaponData.Kind.BEAM:
		beam.active = player.controlled and _ready_to_fire() and Input.is_action_pressed(&"fire") and venting <= 0.0
	else:
		beam.active = false

func _read_buttons() -> void:
	for i in SLOTS.size():
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
			select(SLOTS[i])
	if Input.is_action_just_pressed(&"weapon_next"):
		cycle(1)
	elif Input.is_action_just_pressed(&"weapon_prev"):
		cycle(-1)
	if Input.is_action_just_pressed(&"melee"):
		quick_melee()
	if Input.is_action_just_pressed(&"flare") and _busy <= 0.0:
		flares.throw()
	if Input.is_action_just_pressed(&"grapple"):
		grapple.fire()
	if Input.is_action_just_pressed(&"reload"):
		# Pad reload shares a button with "use"; a thing in view wins.
		if not (Controls.pad_active and player.interact.busy()):
			_reload_buffer = 0.4
	if _reload_buffer > 0.0 and _cool <= 0.0:
		reload()
	if not data:
		return
	if Input.is_action_just_pressed(&"fire"):
		_trigger = 0.16
	if data.automatic and Input.is_action_pressed(&"fire"):
		_trigger = 0.05
	if _trigger > 0.0 and _cool <= 0.0:
		_pull()

func _ready_to_fire() -> bool:
	return _busy <= 0.0 and not _next and player.motor.mode not in [PlayerMotor.Mode.MANTLE, PlayerMotor.Mode.LADDER]

func _pull() -> void:
	if data.kind == WeaponData.Kind.MELEE:
		_trigger = 0.0
		if _ready_to_fire():
			_cool = data.interval
			spanner.swing()
		return
	if data.kind != WeaponData.Kind.GUN:
		return
	if reloading():
		if loaded() <= 0 or _mag_is_out():
			return
		_cancel_reload()
	if not _ready_to_fire():
		return
	if loaded() <= 0:
		_trigger = 0.0
		Sfx.play(&"dry_fire")
		hands.play_empty()
		Settings.rumble(0.15, 0.0, 0.04)
		dry.emit()
		_cool = 0.2
		reload()
		return
	_trigger = 0.0
	_cool = data.interval
	var rounds := 2 if has_effect(current, &"twin") and aiming and loaded() >= 2 else 1
	Game.loadout.loaded[current] = loaded() - rounds
	gun.fire(rounds)
	bloom = minf(bloom + data.bloom, 4.0)
	Game.stats.shots += 1
	fired.emit(current)
	if loaded() <= 0:
		_reload_buffer = data.interval + 0.25

# ---- aiming ------------------------------------------------------------

func _aim(delta: float) -> void:
	var want := false
	if player.controlled and data and data.kind in [WeaponData.Kind.GUN, WeaponData.Kind.BEAM]:
		if Settings.on(&"toggle_aim") or Controls.aim_is_click():
			if Input.is_action_just_pressed(&"aim"):
				_aim_latch = not _aim_latch
			want = _aim_latch
		else:
			want = Input.is_action_pressed(&"aim")
	if reloading() or wheel_open or _next or Input.is_action_just_pressed(&"sprint"):
		_aim_latch = false
	want = want and not reloading() and _busy <= 0.0 and not wheel_open
	aiming = want
	var time := data.aim_time if data else 0.16
	aim_was = aim_amount
	aim_amount = move_toward(aim_amount, 1.0 if want else 0.0, delta / time)

# ---- reloading ---------------------------------------------------------

func reload() -> void:
	if not data or data.kind != WeaponData.Kind.GUN or reloading() or _busy > 0.0:
		return
	_reload_buffer = 0.0
	if loaded() >= data.magazine or reserve() <= 0:
		return
	_reload = 0.0
	_stage = 0
	aiming = false
	hands.play(&"reload", data.reload_time)
	# One recording covers the whole reload, so it is stretched to fit.
	var clip := Sfx.pick(StringName(current + "_reload_out"))
	if clip:
		_reload_sound = Sfx.play(StringName(current + "_reload_out"), null, 0.0, clampf(clip.get_length() / data.reload_time, 0.8, 1.5))

func _mag_is_out() -> bool:
	return data.reload_stages.size() == 1 and _reload > data.reload_time * 0.22 and _stage == 0

func _advance_reload(delta: float) -> void:
	if _reload < 0.0:
		return
	var before := _reload
	_reload += delta
	var opened := data.reload_time * 0.17
	if data.casing and not data.casing_on_shot and before < opened and _reload >= opened:
		for i in data.magazine - loaded():
			eject(data.casing)
	var stages := data.reload_stages
	while _stage < stages.size() and _reload >= stages[_stage] * data.reload_time:
		_stage += 1
		_insert(stages.size())
	if _reload >= data.reload_time:
		_reload = -1.0
		reloaded.emit()
		Sfx.play(StringName(current + "_reload_done"))
		Settings.rumble(0.2, 0.0, 0.05)

func eject(what: StringName) -> void:
	var at := player.view.global_transform
	var side := at.basis.x * randf_range(1.2, 2.0) + at.basis.y * randf_range(0.8, 1.8) - at.basis.z * randf_range(-0.6, 0.4)
	Fx.casing(what, at * Vector3(0.2, -0.17, -0.45), side + player.velocity)

func _insert(stages: int) -> void:
	var room := data.magazine - loaded()
	if room <= 0:
		return
	var each := data.magazine if stages == 1 else ceili(float(data.magazine) / stages)
	var amount := mini(mini(room, each), reserve())
	if amount <= 0:
		return
	Game.loadout.loaded[current] = loaded() + amount
	Game.loadout.reserve[data.ammo] -= amount
	Sfx.play(StringName(current + "_reload_in"))
	Settings.rumble(0.25, 0.1, 0.05)

func _cancel_reload() -> void:
	if reloading():
		_reload = -1.0
		hands.stop()
		if is_instance_valid(_reload_sound):
			_reload_sound.stop()

# ---- selection ---------------------------------------------------------

func select(id: StringName) -> void:
	if id == current or not Game.loadout.has_weapon(id):
		return
	_cancel_reload()
	_next = id
	_trigger = 0.0
	_busy = maxf(_busy, 0.14)
	hands.lower()

func cycle(step: int) -> void:
	var list := owned()
	if list.size() < 2:
		return
	var from := list.find(_next if _next else current)
	select(list[posmod(from + step, list.size())])

func _equip(id: StringName) -> void:
	_next = &""
	if current and current != id:
		_last = current
	current = id
	Game.loadout.current = id
	data = info(id)
	_busy = data.draw_time
	bloom = 0.0
	hands.show_weapon(id, data.draw_time)
	Sfx.play(&"equip")
	weapon_changed.emit(id)

func _read_wheel(delta: float) -> void:
	if Input.is_action_just_pressed(&"weapon_wheel"):
		_wheel_held = 0.0
	if _wheel_held < 0.0:
		return
	if Input.is_action_pressed(&"weapon_wheel"):
		_wheel_held += delta / maxf(Engine.time_scale, 0.1)
		if _wheel_held > WHEEL_DELAY and not wheel_open and owned().size() > 1:
			_open_wheel(true)
		if wheel_open:
			_wheel_aim = (_wheel_aim + player.view.take_wheel_input()).limit_length(1.0)
			if _wheel_aim.length() > 0.45:
				wheel_index = posmod(roundi((_wheel_aim.angle() + PI * 0.5) / TAU * SLOTS.size()), SLOTS.size())
		return
	if wheel_open:
		# Closing it puts the index back to the weapon in hand
		var chosen := SLOTS[wheel_index]
		_open_wheel(false)
		select(chosen)
	else:
		# A tap swaps to the last weapon if there is one, otherwise to the next.
		if _last and _last != current and Game.loadout.has_weapon(_last):
			select(_last)
		else:
			cycle(1)
	_wheel_held = -1.0

func _open_wheel(open: bool) -> void:
	wheel_open = open
	_wheel_aim = Vector2.ZERO
	wheel_index = maxi(SLOTS.find(current), 0)
	Fx.slow_motion(0.2 if open else 1.0)
	wheel_toggled.emit(open)

# ---- quick actions -----------------------------------------------------

func quick_melee() -> void:
	if not Game.loadout.has_weapon(&"spanner") or _busy > 0.0:
		return
	var swing := info(&"spanner")
	_cancel_reload()
	_busy = swing.interval * 0.92
	_trigger = 0.0
	if current != &"spanner":
		hands.borrow(&"spanner", swing.interval)
	spanner.swing()

## Put the weapon aside to use something small (&"injector", &"flare"); blocks firing meanwhile.
func gesture(item: StringName) -> void:
	_cancel_reload()
	_busy = maxf(_busy, hands.gesture(item) * 0.7)

func _cool_heat(delta: float) -> void:
	var lance := info(&"arc_lance")
	if venting > 0.0:
		venting -= delta
		heat = clampf(venting / lance.vent_time, 0.0, 1.0)
	elif not beam.active:
		heat = maxf(heat - lance.cool_rate * delta, 0.0)

func overheat() -> void:
	venting = info(&"arc_lance").vent_time
	heat = 1.0
	hands.play(&"vent", venting)
	Sfx.play(&"arc_lance_vent")
	if has_effect(&"arc_lance", &"vent_blast"):
		Fx.explosion(player.global_position + Vector3.UP, 5.0, 14.0, player, &"arc")

## Stop everything, for cutscenes and death.
func relax() -> void:
	_trigger = 0.0
	_reload_buffer = 0.0
	aiming = false
	beam.active = false
	# No more ticks come after death, and the hum stops in one.
	beam.tick(0.0)
	_cancel_reload()
	if wheel_open:
		_open_wheel(false)
	_wheel_held = -1.0
