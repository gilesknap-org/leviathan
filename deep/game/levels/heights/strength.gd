class_name HeightsStrength extends Interactable
# Test your strength: stop the sweeping needle near the top, and the spanner does the rest.

const TOWER := 5.35

@export var foot := Vector3(0, 0.9, -1.25)

var playing := false
var _sweep := 0.0
var _puck: Node3D
var _height := 0.0
var _goal := 0.0
var _up := false
var _card := HeightsCard.new()
var _armed := false
var _player: Player
var _best := 0

func _ready() -> void:
	super()
	add_to_group(&"heights_strength")
	verb = "Test your strength"
	extra_reach = 0.6
	_best = int(Game.flag(&"score_strength")) if Game.flag(&"score_strength") else 0
	_puck = HeightsParts.part(self, "puck")
	add_child(_puck)
	_puck.position = foot
	_card.hide()
	add_child(_card)

func can_use(p: Player) -> bool:
	return super(p) and not playing and not Game.in_combat() and _height < 0.05

func _use(player: Player) -> void:
	_player = player
	playing = true
	_armed = false
	_sweep = 0.0
	player.set_control(false)
	player.view.set_facing(global_rotation.y, 0.12)
	_card.show()
	_card.score("Test your strength")
	_card.hint("{fire} Swing     {interact} Walk away with dignity")

func _process(delta: float) -> void:
	if not playing:
		return
	if Game.in_combat():
		_leave()
		return
	_sweep += delta
	# Quick at the top, where it matters
	var power := pow(0.5 - 0.5 * cos(_sweep * 3.6), 0.8)
	_card.meter(power, 0.97)
	if not _armed:
		_armed = not Input.is_action_pressed(&"interact") and not Input.is_action_pressed(&"fire")
		return
	if Input.is_action_just_pressed(&"fire"):
		_swing(power)
	elif Input.is_action_just_pressed(&"interact"):
		_leave()

func _leave() -> void:
	playing = false
	_card.hide()
	_card.meter(-1.0)
	if is_instance_valid(_player):
		_player.set_control(true)

func _swing(power: float) -> void:
	playing = false
	_card.meter(-1.0)
	_card.hint("")
	_player.arsenal.select(&"spanner")
	await get_tree().create_timer(0.35, false).timeout
	_player.arsenal.spanner.swing()
	await get_tree().create_timer(0.17, false).timeout
	Sfx.play(&"spanner_hit_metal", global_position, 4.0)
	Fx.shake(0.4)
	Settings.rumble(0.6, 1.0, 0.2)
	_goal = clampf(power * 1.04, 0.05, 1.0)
	_up = true

func _physics_process(delta: float) -> void:
	if _up:
		_height = move_toward(_height, _goal, delta * maxf(2.6 * (1.15 - _height / maxf(_goal, 0.01)), 0.12))
		if _height >= _goal - 0.01:
			_up = false
			_result()
	elif _height > 0.0 and not playing:
		_height = maxf(_height - delta * 0.5, 0.0)
	_puck.position = foot + Vector3.UP * _height * TOWER

func _result() -> void:
	var score := roundi(_goal * 100.0)
	_best = maxi(_best, score)
	Game.set_flag(&"score_strength", _best)
	var words := ["Office staff", "Tea trolley", "Promising", "Foreman", "Two foremen"]
	if _goal >= 0.97:
		HeightsParts.play(self, "bell", foot + Vector3.UP * TOWER, 8.0, 1.0, 120.0)
		Fx.burst(&"sparks_big", _puck.global_position, Vector3.UP, 1.4)
		_card.score("%d   You rang the bell" % score)
		if not Game.flag(&"heights_bell"):
			Game.set_flag(&"heights_bell")
			Pickup.drop(get_parent(), to_global(Vector3(1.0, 1.0, 0.6)), &"amber", 1)
	else:
		_card.score("%d   %s" % [score, words[clampi(int(_goal * 5.0), 0, 4)]])
	await get_tree().create_timer(1.6, false).timeout
	_card.hide()
	if is_instance_valid(_player):
		_player.set_control(true)
