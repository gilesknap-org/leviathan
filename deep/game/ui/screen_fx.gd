class_name ScreenFx extends ColorRect
# Full-screen effects of being hurt, burnt, healed, close to death, or holding still in a cutscene.

var player: Player
var _hurt := 0.0
var _heal := 0.0
var _acid := 0.0
var _side := 0.0
var _mat := ShaderMaterial.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat.shader = load("res://core/shaders/screen_fx.gdshader")
	material = _mat

func setup(owner_player: Player) -> void:
	player = owner_player
	player.hurt.connect(func(amount: float, angle: float, hit: Hit) -> void:
		if hit.kind == &"acid":
			_acid = 1.0
		else:
			_hurt = clampf(_hurt + amount / 28.0, 0.35, 1.0)
			_side = angle)
	player.healed.connect(func() -> void: _heal = 1.0)

func _process(delta: float) -> void:
	if not player:
		return
	_hurt = maxf(_hurt - delta * 1.8, 0.0)
	_heal = maxf(_heal - delta * 1.1, 0.0)
	_acid = maxf(_acid - delta * 2.2, 0.0)
	var low := 1.0 - clampf(player.health / 38.0, 0.0, 1.0) if player.alive else 1.0
	_mat.set_shader_parameter(&"hurt", _hurt)
	_mat.set_shader_parameter(&"side", Vector2(sin(_side), -cos(_side)))
	_mat.set_shader_parameter(&"heal", _heal)
	_mat.set_shader_parameter(&"acid", _acid)
	_mat.set_shader_parameter(&"low", low)
	_mat.set_shader_parameter(&"still", 1.0 if Settings.on(&"reduce_motion") else 0.0)
	var speed := player.motor.mode == PlayerMotor.Mode.DASH
	_mat.set_shader_parameter(&"rush", 1.0 if speed and not Settings.on(&"reduce_motion") else 0.0)
	visible = _hurt + _heal + _acid + low > 0.001 or speed
