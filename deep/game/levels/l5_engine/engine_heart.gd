class_name EngineHeart extends Node3D
# Her heart: the pace, the light it throws, and what it does when it stops and when it starts.

signal cracked

const PACE: Array[float] = [9.0, 11.0, 12.5, 14.0]
const SKIN := "res://levels/l5_engine/materials/%s.tres"
## Lamps round the heart: angle, distance, height, share.
const LAMPS := [[-35.0, 17.0, 19.0, 1.0], [35.0, 18.0, 27.0, 0.9], [-120.0, 17.0, 24.0, 1.0], [150.0, 17.0, 20.0, 0.9], [90.0, 17.0, 9.0, 0.6], [-70.0, 14.0, 6.0, 0.7]]

var life := 1.0
## Between the wound and whoever stands before it, and how far round it the root withers.
const WOUND := Vector3(12.0, 18.6, 6.93)
const BARE := 3.9

var healed := 0.0
var hand := 0.0
var hand_at := Vector3.ZERO
var piece: EngineSetPiece
var _lamps: Array[OmniLight3D] = []
var _skin: Array[ShaderMaterial] = []
var _rock: ShaderMaterial
var _root: ShaderMaterial
var _age := 99.0
var _slowing: Tween
var _flare := 0.0
## The real heart's materials and how brightly each was painted to glow.
var _real := {}

func _ready() -> void:
	for id: String in ["heart", "infection"]:
		var m: ShaderMaterial = load(SKIN % id)
		for key: String in ["gone", "healed", "hand"]:
			m.set_shader_parameter(key, 0.0)
		m.set_shader_parameter(&"life", 1.0)
		m.set_shader_parameter(&"bare", 0.0)
		m.set_shader_parameter(&"light", 1.0)
		_skin.append(m)
	_root = _skin[1]
	_rock = load(SKIN % "engine_rock")
	for spot: Array in LAMPS:
		var lamp := OmniLight3D.new()
		var a := deg_to_rad(spot[0])
		lamp.position = Vector3(sin(a) * spot[1], spot[2], cos(a) * spot[1])
		lamp.omni_range = 46.0
		lamp.omni_attenuation = 1.1
		lamp.light_size = 2.0
		lamp.light_specular = 0.6
		lamp.light_volumetric_fog_energy = 0.45
		lamp.shadow_enabled = false
		add_child(lamp)
		_lamps.append(lamp)
	piece = EngineSetPiece.new()
	piece.model = "res://models/setpieces/heart.glb"
	piece.stands_in = ["Heart"]
	add_child(piece)
	if piece.real:
		# Turned and raised until the place where the bore went in is under the bore
		piece.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(200.6)).scaled(Vector3.ONE * 1.12), Vector3(0.0, 4.1, 0.0))
		for m: MeshInstance3D in piece.real.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				var painted := m.get_active_material(i) as StandardMaterial3D
				if painted and painted.emission_enabled:
					var skin: Material = painted.duplicate() if not EngineHeartCut.on or painted.transparency or not painted.albedo_texture else EngineHeartCut.skin(painted)
					m.set_surface_override_material(i, skin)
					_real[skin] = painted.emission_energy_multiplier
			if m.name == "heart_inside":
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				EngineStill.stand_in(m, m, EngineHeartCut.shade() if EngineHeartCut.on else null)
		if EngineHeartCut.on:
			_skin.append(EngineHeartCut.foot(Game.level.find_child("Heart", true, false), _skin[0]))

func feeds_shut() -> int:
	return int(bool(Game.flag(&"l5_feed_1"))) + int(bool(Game.flag(&"l5_feed_2"))) + int(bool(Game.flag(&"l5_feed_3")))

## Called when a feed closes, and at the start. She takes a few beats to believe it.
func ease_pace(at_once := false) -> void:
	var goal := PACE[feeds_shut()]
	if _slowing:
		_slowing.kill()
	if at_once:
		WorldFx.current.interval = goal
		return
	_slowing = create_tween()
	_slowing.tween_property(WorldFx.current, "interval", goal, 9.0).set_trans(Tween.TRANS_SINE)

## The Brood is dead and the root lets go of the wound: collar, bar and irons come out of it.
func bare_wound(at_once := false) -> void:
	_root.set_shader_parameter(&"bare_at", WOUND)
	if at_once:
		_root.set_shader_parameter(&"bare", BARE)
		return
	create_tween().tween_method(func(v: float) -> void: _root.set_shader_parameter(&"bare", v), 0.0, BARE, 5.0).set_trans(Tween.TRANS_SINE)

## The bore is out. Nothing in here moves.
func stop() -> void:
	WorldFx.current.beating = false
	piece.play(&"still")
	var t := create_tween().set_parallel()
	t.tween_property(self, "life", 0.0, 3.5)

## A stroke on the iron: a ring of light runs out from the wound and is gone.
func stir(amount: float) -> void:
	_flare = amount

## A cue of l5_wake: the case she sleeps in gives way.
func crack() -> void:
	cracked.emit()

func answer() -> void:
	var world := WorldFx.current
	world.interval = 9.0
	world.beating = true
	life = 1.0
	world.knock(1.0)
	_flare = 2.4
	create_tween().tween_property(self, "healed", 1.0, 7.0).set_trans(Tween.TRANS_SINE)
	create_tween().tween_method(func(v: float) -> void: _root.set_shader_parameter(&"gone", v), 0.0, 1.1, 5.0)

func already_well() -> void:
	life = 1.0
	healed = 1.0
	_root.set_shader_parameter(&"gone", 1.1)

func _process(delta: float) -> void:
	var world := WorldFx.current
	if not world:
		return
	var before := _age
	_age = world.since if world.beating else _age + delta
	if world.beating and _age < before:
		piece.play(&"beat")
	_flare = move_toward(_flare, 0.0, delta * 0.8)
	for m in _skin:
		m.set_shader_parameter(&"age", _age)
		m.set_shader_parameter(&"life", life)
		m.set_shader_parameter(&"healed", healed)
		m.set_shader_parameter(&"light", 1.0 + _flare)
		m.set_shader_parameter(&"hand", hand)
		m.set_shader_parameter(&"hand_at", hand_at)
	_rock.set_shader_parameter(&"life", life)
	_rock.set_shader_parameter(&"healed", healed)
	# Through the thin places: the first stroke, the second, and a slow fading
	var pulse := exp(-pow((_age - 0.2) / 0.22, 2.0)) + 0.8 * exp(-maxf(_age - 0.55, 0.0) * 0.65) * smoothstep(0.35, 0.6, _age)
	for skin: Material in _real:
		var glow: float = _real[skin] * (life * (1.4 + 9.0 * pulse) + _flare * 3.0) * lerpf(1.0, 1.4, healed)
		if skin is ShaderMaterial:
			(skin as ShaderMaterial).set_shader_parameter(&"energy", glow)
		else:
			(skin as StandardMaterial3D).emission_energy_multiplier = glow
	var warm := Color("ff8450").lerp(Color("ffb49a"), healed)
	for i in _lamps.size():
		var share: float = LAMPS[i][3]
		var late: float = (30.0 - LAMPS[i][2]) / 60.0
		var knock := exp(-pow((_age - 0.15 - late) / 0.30, 2.0)) + 0.7 * exp(-maxf(_age - 0.5 - late, 0.0) * 1.1) * float(_age > 0.3 + late)
		_lamps[i].light_energy = share * (life * (0.42 + 2.7 * knock) + _flare * 1.2) * lerpf(1.0, 1.5, healed)
		_lamps[i].light_color = warm
