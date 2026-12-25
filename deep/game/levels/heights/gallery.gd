class_name HeightsGallery extends Interactable
# The shooting gallery. Forty seconds, real rivets, ducks on three chains; ammunition is the house's.
# The first win stops the ducks. Something else keeps moving.

signal won(points: int)

const LANES := [{z = 33.0, y = 0.95, v = 1.5, kind = "duck", worth = 10}, {z = 35.2, y = 1.75, v = -2.1, kind = "duck", worth = 20}, {z = 37.4, y = 2.55, v = 3.0, kind = "duck_fast", worth = 30}]
const ROUND := 40.0
const TARGET := 200

@export var left := 26.8
@export var right := 37.2
@export var floor_y := 0.6

var points := 0
var best := 0
var time := 0.0
var playing := false
var stopped := false
var _ducks: Array[Node3D] = []
var _card := HeightsCard.new()
var _kept := {}
var _shoot: Array = []
var _bell := false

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
			d.kind = "duck_gold" if gold else String(LANES[lane].kind)
			d.worth = 100 if gold else int(LANES[lane].worth)
			d.lane = lane
			d.at = float(i) / 6.0
			d.shot.connect(_on_shot)
			add_child(d)
			_ducks.append(d)
	_run(0.0)

func can_use(p: Player) -> bool:
	return super(p) and not playing and not Game.in_combat() and Game.loadout.has_weapon(&"rivet_gun")

func _use(player: Player) -> void:
	points = 0
	time = ROUND
	playing = true
	_bell = false
	var l := Game.loadout
	_kept = {loaded = l.loaded.get(&"rivet_gun", l.loaded.get("rivet_gun", 0)), reserve = l.reserve.rivets}
	player.arsenal.select(&"rivet_gun")
	_card.show()
	for d: HeightsDuck in _ducks:
		d.raise()
	HeightsParts.chirp(self, "bell")

func _on_shot(d: HeightsDuck) -> void:
	if not playing:
		return
	points += d.worth
	HeightsParts.chirp(self, "coin" if d.worth >= 100 else "duck", 1.0 + d.lane * 0.18)
	Settings.rumble(0.25, 0.0, 0.06)

func _physics_process(delta: float) -> void:
	if not stopped:
		_run(delta)
	if not playing:
		return
	time -= delta
	var p := HeightsParts.player(self)
	# The house's rivets, not yours
	if p:
		Game.loadout.reserve.rivets = 60
	_card.score("%d points     %d s" % [points, ceili(maxf(time, 0.0))])
	_card.hint("Score %d to win a token" % TARGET if points < TARGET else "Token won. Rivets still free")
	if time < 5.0 and not _bell:
		_bell = true
		HeightsParts.chirp(self, "bell", 1.3)
	if time <= 0.0 or (p and p.global_position.distance_to(global_position) > 7.0):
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
	playing = false
	var l := Game.loadout
	l.loaded[&"rivet_gun"] = _kept.loaded
	l.reserve.rivets = _kept.reserve
	HeightsParts.chirp(self, "bell", 0.8)
	best = maxi(best, points)
	Game.set_flag(&"score_gallery", best)
	var win := points >= TARGET
	_card.score("%d  %s" % [points, "Winner!" if win else "Haldie says try again"])
	_card.hint("")
	won.emit(points)
	await get_tree().create_timer(3.0, false).timeout
	if not playing:
		_card.hide()

func halt() -> void:
	stopped = true
	HeightsParts.play(self, "sun_squeal", Vector3(0, 1, 6), 0.0, 0.8, 40.0)
