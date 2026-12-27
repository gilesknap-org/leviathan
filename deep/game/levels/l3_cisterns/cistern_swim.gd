class_name CisternSwim extends CanvasLayer
# Swimming, for the pools of this level. Runs just before the player's own tick and only ever changes their
# velocity: afloat you tread water, crouch dives, jump climbs out. Held breath, then a slow drowning.

const FLOAT := 1.28	# feet this far under when treading water
const SPEED := 3.1
const LYING := 0.75	# and so far when down
const BREATH := 12.0
const DROWN := 9.0	# health per second once out of breath

var player: Player
var afloat := false
var under := false
var breath := BREATH
var _veil := ColorRect.new()
var _mat := ShaderMaterial.new()
var _stroke := 0.0
var _hurt := 0.0
var _air := 1.0

func setup(who: Player) -> void:
	player = who
	process_physics_priority = -1
	layer = 1
	_mat.shader = load("res://levels/l3_cisterns/underwater.gdshader")
	_veil.material = _mat
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.hide()
	add_child(_veil)

func _exit_tree() -> void:
	Settings.muffle(0.0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if not player.alive:
		_drift(delta)
		return
	var m := player.motor
	var pool := m.water as WaterVolume
	var depth := pool.surface_y() - player.global_position.y if is_instance_valid(pool) else -1.0
	var head := depth > m.eye + 0.02
	if head != under:
		under = head
		Settings.muffle(0.85 if under else 0.0)
		Sfx.play(&"splash" if Sfx.has(&"splash") else &"step_water", null, -8.0, 0.8)
	_breathe(delta)
	var lifted := depth > FLOAT + 0.12 or (afloat and depth > FLOAT - 0.35)
	afloat = lifted and m.mode == PlayerMotor.Mode.WALK
	if afloat:
		_swim(m, depth, delta)

func _swim(m: PlayerMotor, depth: float, delta: float) -> void:
	var v := player.velocity
	var wish := m._wish()
	var flat := Vector3(v.x, 0, v.z).move_toward(wish * SPEED, 10.0 * delta)
	var rise := clampf((depth - FLOAT) * 2.4, -1.6, 1.5)
	if m.held(&"crouch"):
		rise = -1.9
	elif under and m.held(&"jump"):
		rise = 2.6
	elif wish.length() > 0.3 and player.is_on_wall():
		# Pushing at a bank lifts you far enough to get a foot on it
		rise = 2.6
	var up := move_toward(v.y, rise, 16.0 * delta)
	# The motor is about to add a tick of gravity; give it back beforehand.
	player.velocity = Vector3(flat.x, up + PlayerMotor.GRAVITY * delta * (1.25 if up < 0.0 else 1.0), flat.z)
	_stroke += flat.length() * delta
	if _stroke > 2.1:
		_stroke = 0.0
		Sfx.play(&"step_water", player.global_position + Vector3.UP, -7.0, 0.85)
		Game.make_noise(player.global_position, 5.0, player)

## Whoever falls in deep water comes up and floats, where the other can get at them. Nobody is left lying on the bed.
func _drift(delta: float) -> void:
	var pool := player.motor.water as WaterVolume
	if not Coop.active or not is_instance_valid(pool):
		return
	var depth := pool.surface_y() - player.global_position.y
	if depth < LYING:
		return
	if under:
		under = false
		Settings.muffle(0.0)
	breath = BREATH
	# The player's own tick is about to take away as much again
	player.velocity.y = move_toward(player.velocity.y, clampf((depth - LYING) * 2.4, 0.0, 1.8), 16.0 * delta) + 20.0 * delta

func _breathe(delta: float) -> void:
	breath = maxf(breath - delta, 0.0) if under else minf(breath + delta * 5.0, BREATH)
	if under and breath <= 0.0:
		_hurt -= delta
		if _hurt <= 0.0:
			_hurt = 1.0
			player.take_hit(Hit.make(DROWN, &"drown", player if Coop.active else null, player.eye_position(), Vector3.UP))
	else:
		_hurt = 0.0

func _process(delta: float) -> void:
	_air = move_toward(_air, 1.0 if under else 0.0, delta * 6.0)
	_veil.visible = _air > 0.01 and not Story.in_cutscene
	_mat.set_shader_parameter("amount", _air)
	_mat.set_shader_parameter("panic", 1.0 - clampf(breath / (BREATH * 0.6), 0.0, 1.0))
