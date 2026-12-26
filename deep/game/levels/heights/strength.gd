class_name HeightsStrength extends Interactable
# Test your strength: stop the sweeping needle near the top, and the spanner does the rest.
# Of two, one plays, on their own machine, and both see the puck and the score. If the other one's spanner comes down on
# the plate in the same moment, it rings whatever the needle said.

const TOWER := 5.35
## How far apart two blows may be and still be one.
const MOMENT := 0.45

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
## This machine's player has the controls taken away by it.
var _mine := false
## The other one plays.
var _theirs := false
var _two := false
var _since := 0.0
## Host: seconds since whoever does not play swung at the plate.
var _second := INF

func _ready() -> void:
	super()
	add_to_group(&"heights_strength")
	add_to_group(&"coop_local")
	Story.cutscene_started.connect(func(_id: StringName) -> void: _leave())
	Coop.partner_left.connect(func() -> void: _theirs = false)
	verb = "Test your strength"
	extra_reach = 0.6
	_best = int(Game.flag(&"score_strength")) if Game.flag(&"score_strength") else 0
	_puck = HeightsParts.part(self, "puck")
	add_child(_puck)
	_puck.position = foot
	_card.hide()
	add_child(_card)

func can_use(p: Player) -> bool:
	return super(p) and not playing and not _theirs and not Game.in_combat() and _height < 0.05

func _use(player: Player) -> void:
	_player = player
	playing = true
	_mine = true
	HeightsParts.pass_on(self, &"take", true)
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
	if HeightsParts.in_menu(_player):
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
	if not playing:
		return
	playing = false
	_card.meter(-1.0)
	_let_go()

func _let_go() -> void:
	_card.hide()
	if not _mine:
		return
	_mine = false
	HeightsParts.pass_on(self, &"take", false)
	HeightsParts.let_go(_player)

func _swing(power: float) -> void:
	playing = false
	_card.meter(-1.0)
	_card.hint("")
	_player.arsenal.select(&"spanner")
	await get_tree().create_timer(0.35, false).timeout
	_player.arsenal.spanner.swing()
	await get_tree().create_timer(0.17, false).timeout
	Fx.shake(0.4)
	Settings.rumble(0.6, 1.0, 0.2)
	Coop.ask(self, &"hit", clampf(power * 1.04, 0.05, 1.0))

func coop_asked(player: Player, what: StringName, value: Variant) -> void:
	var own := Coop.mine(player)
	match what:
		&"take":
			if value is bool and not own:
				if value and _mine:
					# Whoever has only just joined does not know that it is taken
					Coop.tell(self, &"take", true)
				elif not value or player.global_position.distance_to(global_position) <= 5.0:
					_theirs = value
		&"hit":
			if value is float and not _up and (_mine if own else _theirs):
				Sfx.play(&"striker", global_position)
				Coop.tell(self, &"up", clampf(value, 0.05, 1.0))
				if _second < MOMENT:
					Coop.tell(self, &"both")

func coop_told(what: StringName, value: Variant) -> void:
	match what:
		&"take":
			if Coop.guest:
				# Both stepped up at once: the host was first
				if value:
					_leave()
				_theirs = value
		&"up":
			_goal = value
			_up = true
			_two = false
			_since = 0.0
		&"both":
			_goal = 1.0
			_up = true
			_two = true

## Host: does the one who only watches swing a spanner at the plate?
func _watch(delta: float) -> void:
	_second += delta
	if not Coop.together() or _mine == _theirs:
		return
	var p: Player = Coop.people.partner if _mine else HeightsParts.player(self)
	var swings: bool = Coop.people.partner.flags & CoopPartner.SWING != 0 if _mine else p.arsenal.spanner._time >= 0.0
	var to := to_global(foot) - p.eye_position()
	if not swings or to.length() > 3.2 or p.view.forward().dot(to.normalized()) < 0.6:
		return
	_second = 0.0
	if _up and not _two and _since < MOMENT:
		Coop.tell(self, &"both")

func _physics_process(delta: float) -> void:
	if Coop.host:
		_watch(delta)
	if _up:
		_since += delta
		_height = move_toward(_height, _goal, delta * maxf(2.6 * (1.15 - _height / maxf(_goal, 0.01)), 0.12))
		# Of two, the second blow may still be on its way
		if _height >= _goal - 0.01 and (_since > MOMENT + 0.15 or not Coop.together()):
			_up = false
			_result()
	elif _height > 0.0 and not playing:
		_height = maxf(_height - delta * 0.5, 0.0)
	_puck.position = foot + Vector3.UP * _height * TOWER

func _result() -> void:
	var score := roundi(_goal * 100.0)
	_best = maxi(_best, score)
	Game.set_flag(&"score_strength", _best)
	if not _mine:
		var me := HeightsParts.player(self)
		_card.visible = me and me.controlled and me.global_position.distance_to(global_position) < 14.0
		_card.hint("")
	var words := ["Office staff", "Tea trolley", "Loaded tea trolley", "Foreman", "Two foremen"]
	if _goal >= 0.97:
		HeightsParts.play(self, "tower_bell", foot + Vector3.UP * TOWER, 8.0, 1.0, 120.0)
		_card.score("%d   %s" % [score, words[4] if _two else "You rang the bell"])
		if Coop.host:
			Fx.burst(&"sparks_big", _puck.global_position, Vector3.UP, 1.4)
		if Coop.host and not Game.flag(&"heights_bell"):
			Game.set_flag(&"heights_bell")
			Pickup.drop(get_parent(), to_global(Vector3(1.0, 1.0, 0.6)), &"amber", 1)
	else:
		_card.score("%d   %s" % [score, words[clampi(int(_goal * 5.0), 0, 4)]])
	await get_tree().create_timer(1.6, false).timeout
	_let_go()
