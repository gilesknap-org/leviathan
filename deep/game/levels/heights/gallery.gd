class_name HeightsGallery extends Interactable
# The shooting gallery. Forty seconds, real rivets, ducks on three chains; ammunition is the house's.
# The first win stops the ducks. Something else keeps moving.
# Two shoot for the same card. The host counts; each machine lends its own player the house's rivets while they stand there.

signal won(points: int)

const LANES := [{z = 33.0, y = 0.95, v = 1.5, kind = "duck", worth = 10}, {z = 35.2, y = 1.75, v = -2.1, kind = "duck", worth = 20}, {z = 37.4, y = 2.55, v = 3.0, kind = "duck_fast", worth = 30}]
const ROUND := 40.0
const TARGET := 200
const LEASH := 7.0

@export var left := 26.8
@export var right := 37.2
@export var floor_y := 0.6

var points := 0
var best := 0
var time := 0.0
var playing := false
var stopped := false
## The card is won, and what comes of it has begun. Not kept: whoever dies in the fight that follows must win it again.
var _won := false
var _ducks: Array[Node3D] = []
var _card := HeightsCard.new()
var _shoot: Array = []
var _bell := false
## This machine's player has the house's rivets.
var _lent := false
var _round := 0
var _closed := 0
var _word := 0.0

func _ready() -> void:
	super()
	add_to_group(&"heights_gallery")
	verb = "Shoot the ducks"
	extra_reach = 0.6
	best = int(Game.flag(&"score_gallery")) if Game.flag(&"score_gallery") else 0
	_card.hide()
	add_child(_card)
	for lane in LANES.size():
		for i in 6:
			var gold := lane == 1 and i == 3
			var d := HeightsDuck.new()
			d.name = "Duck%d%d" % [lane, i]
			d.kind = "duck_gold" if gold else String(LANES[lane].kind)
			d.worth = 100 if gold else int(LANES[lane].worth)
			d.lane = lane
			d.at = float(i) / 6.0
			d.shot.connect(_on_shot)
			add_child(d)
			_ducks.append(d)
	_run(0.0)

func can_use(p: Player) -> bool:
	return super(p) and not playing and not stopped and not _won and not Game.flag(&"heights_arcade_done") and not Game.in_combat() and Game.loadout.has_weapon(&"rivet_gun")

func _use(_player: Player) -> void:
	Coop.tell(self, &"start", _round + 1)

func coop_told(what: StringName, value: Variant) -> void:
	match what:
		&"start":
			points = 0
			time = ROUND
			playing = true
			_bell = false
			_round = value
			for d: HeightsDuck in _ducks:
				d.raise()
			HeightsParts.chirp(self, "bell")
			_lend()
		&"shot":
			var d: HeightsDuck = _ducks[value]
			if d.down <= 0.0:
				d.fall()
			if not playing:
				return
			points += d.worth
			HeightsParts.chirp(self, "coin" if d.worth >= 100 else "duck", 1.0 + d.lane * 0.18)
			if _lent:
				Settings.rumble(0.25, 0.0, 0.06)
		&"over":
			_close(value)
		&"now":
			# How things stand: where the ducks are, and what is on the card
			if Coop.guest:
				for i in _ducks.size():
					_ducks[i].at = value[0][i]
				# It may be older than the bell that ended the round
				if value[2] > 0.0 and value[3] != _closed:
					playing = true
					_round = value[3]
					points = value[1]
					time = value[2]

func _on_shot(d: HeightsDuck) -> void:
	Coop.tell(self, &"shot", _ducks.find(d))

func _here() -> bool:
	var p := HeightsParts.player(self)
	return p and p.global_position.distance_to(global_position) <= LEASH

func _lend() -> void:
	if _lent or not _here() or not Game.loadout.has_weapon(&"rivet_gun"):
		return
	_lent = true
	var l := Game.loadout
	l.own = {loaded = {&"rivet_gun": l.loaded.get(&"rivet_gun", 0)}, reserve = {&"rivets": l.reserve.rivets}}
	HeightsParts.player(self).arsenal.select(&"rivet_gun")
	_card.show()

func _take_back() -> void:
	if not _lent:
		return
	_lent = false
	var l := Game.loadout
	l.loaded = l.own_loaded()
	l.reserve = l.own_reserve()
	l.own = {}

func _exit_tree() -> void:
	_take_back()

func _physics_process(delta: float) -> void:
	if not stopped:
		_run(delta)
	if Coop.host and Coop.together():
		_word -= delta
		if _word <= 0.0:
			_word = 1.0
			Coop.tell(self, &"now", [_ducks.map(func(d: HeightsDuck) -> float: return d.at), points, time if playing else 0.0, _round], true)
	if not playing:
		return
	time -= delta
	if Coop.together():
		if _here():
			_lend()
		elif _lent:
			_take_back()
			_card.hide()
	# The house's rivets, not yours
	if _lent:
		Game.loadout.reserve.rivets = 60
	_card.score("%d points     %d s" % [points, ceili(maxf(time, 0.0))])
	_card.hint("Score %d to win a token" % TARGET if points < TARGET else "Token won. Rivets still free")
	if time < 5.0 and not _bell:
		_bell = true
		HeightsParts.chirp(self, "bell", 1.3)
	if Coop.host and (time <= 0.0 or not HeightsParts.anyone(self, global_position, LEASH)):
		_end()

func _run(delta: float) -> void:
	for d: HeightsDuck in _ducks:
		var l: Dictionary = LANES[d.lane]
		var span := right - left
		d.at = fposmod(d.at + float(l.v) * delta / span * (1.25 if playing else 0.6), 1.0)
		var edge := minf(d.at, 1.0 - d.at) * span
		d.position = to_local(Vector3(left + d.at * span, floor_y + float(l.y) + sin(d.at * 40.0) * 0.05 - clampf(0.5 - edge, 0.0, 0.5) * 1.6, l.z))
		d.rotation.y = 0.0 if float(l.v) > 0.0 else PI

func _end() -> void:
	Coop.tell(self, &"over", points)
	won.emit(points)

func _close(got: int) -> void:
	playing = false
	_closed = _round
	points = got
	_won = points >= TARGET
	_take_back()
	HeightsParts.chirp(self, "bell", 0.8)
	best = maxi(best, points)
	Game.set_flag(&"score_gallery", best)
	_card.score("%d  %s" % [points, "Winner!" if points >= TARGET else "Haldie says try again"])
	_card.hint("")
	var mine := _round
	await get_tree().create_timer(3.0, false).timeout
	if mine == _round:
		_card.hide()

func halt() -> void:
	stopped = true
	HeightsParts.play(self, "sun_squeal", Vector3(0, 1, 6), 0.0, 0.8, 40.0)
