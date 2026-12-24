class_name PlayerSound extends Node
# Footsteps by surface, landing, breath and heartbeat; also what enemies hear of Marlow.

var player: Player
var _beat := 0.0
var _heart := AudioStreamPlayer.new()

func setup(owner_player: Player) -> void:
	player = owner_player
	var m := player.motor
	m.stepped.connect(_on_step)
	m.landed.connect(_on_landed)
	m.jumped.connect(func() -> void: Sfx.play(&"player_jump", null, -6.0))
	m.dashed.connect(_on_dash)
	m.slid.connect(func() -> void: _loud(&"player_slide", 9.0))
	var beat := Sfx.pick(&"low_health")
	if beat:
		_heart.stream = Sfx.looped(beat)
	_heart.bus = &"Sfx"
	add_child(_heart)

func _process(delta: float) -> void:
	var hurt := 1.0 - clampf(player.health / 35.0, 0.0, 1.0)
	if not player.alive:
		hurt = 1.0
	Settings.muffle(hurt * 0.55 if player.alive else 0.85)
	if hurt <= 0.0 or not player.alive:
		_heart.stop()
		return
	var pace := lerpf(1.0, 1.3, hurt)
	_heart.pitch_scale = pace
	_heart.volume_db = Sfx.level(&"low_health") + lerpf(-10.0, 3.0, hurt)
	if _heart.stream and not _heart.playing:
		_heart.play()
		_beat = 0.0
	# The recording holds two beats in 1.8 s.
	_beat -= delta * pace
	if _beat <= 0.0:
		_beat += 0.9
		Settings.rumble(0.0, 0.25 + 0.3 * hurt, 0.07)
		await get_tree().create_timer(0.17, false).timeout
		Settings.rumble(0.0, 0.15 + 0.2 * hurt, 0.05)

func surface() -> StringName:
	if player.motor.wading > 0.03:
		return &"water"
	var from := player.global_position + Vector3.UP * 0.3
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.9, Layers.WORLD)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	return Surfaces.of(hit.collider) if hit else &"metal"

func _on_step(strength: float) -> void:
	var kind := surface()
	var run := "_run" if strength >= 1.0 else ""
	Sfx.play(StringName("step_" + kind + run), player.global_position + Vector3.UP * 0.1, lerpf(-12.0, 0.0, minf(strength, 1.0)))
	if strength >= 1.0:
		Settings.rumble(0.04, 0.0, 0.04)
	# Crouching is silent on stone, nearly so elsewhere; metal and water carry.
	var carry := 1.35 if kind in [&"metal", &"grate", &"water"] else 1.0
	var radius := 1.4 if strength < 0.5 else (6.0 if strength < 0.9 else 15.0)
	Game.make_noise(player.global_position, radius * carry, player)

func _on_landed(speed: float) -> void:
	if speed < 3.0:
		return
	var ground := surface()
	Sfx.play(StringName("land_" + ground), null, clampf(-16.0 + speed, -12.0, 0.0))
	# The thud is the same everywhere; what is underfoot tells grass from sand from plate.
	Sfx.play(StringName("step_" + ground + "_run"), player.global_position + Vector3.UP * 0.1, clampf(-9.0 + speed, -4.0, 3.0))
	Settings.rumble(0.1, clampf(speed / 18.0, 0.1, 0.7), 0.12)
	Game.make_noise(player.global_position, clampf(speed * 1.3, 4.0, 16.0), player)

func _on_dash() -> void:
	_loud(&"player_dash", 8.0)
	Settings.rumble(0.35, 0.1, 0.12)

func _loud(sound: StringName, radius: float) -> void:
	Sfx.play(sound, null, -4.0)
	Game.make_noise(player.global_position, radius, player)
