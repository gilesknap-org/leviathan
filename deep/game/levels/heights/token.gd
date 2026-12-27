class_name HeightsToken extends Interactable
# One of the three brass tokens. Stays out of sight until the flag in `after` is set. `token_cue.gd` tells the players that it
# has to be picked up. The host works out who has won it: whoever made the last hit in the arcade, whoever held the railway's GO
# last, whoever stands on the lake's island first.

const Cue := preload("res://levels/heights/token_cue.gd")
## The lake's token lies there from the start: it is only pointed out once somebody has come to it.
const LAKE := &"heights_lake_found"

@export var which := "arcade"
@export var after := &""
var cue := Cue.new()
var _coin: Node3D
var _hand: Player
var _frame: SignalFrame

func _ready() -> void:
	super()
	verb = Cue.WORDS
	once = true
	_coin = HeightsParts.part(self, "token")
	_coin.rotation.x = PI * 0.5
	add_child(_coin)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffd27a")
	glow.light_energy = 0.8
	glow.omni_range = 2.5
	add_child(glow)
	if Game.flag(StringName("heights_token_" + which)):
		cue.free()
		queue_free()
		return
	add_child(cue)
	Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void:
		if Coop.guest and id == StringName("heights_token_" + which):
			# The host's copy has been taken
			HeightsParts.chirp(Game.level, "coin")
			queue_free()
		else:
			_show())
	_show()

func _show() -> void:
	enabled = after == &"" or bool(Game.flag(after))
	if enabled and not visible:
		_ring()
		_won(_hand)
	visible = enabled

## It comes out where nobody is looking: heard once the puzzle's own music is over.
func _ring() -> void:
	await get_tree().create_timer(3.6, false).timeout
	HeightsParts.chirp(self, "coin")

## Something to point out: it can be taken, and is not still to be found.
func known() -> bool:
	return enabled and (after != &"" or bool(Game.flag(LAKE)))

func _won(by: Player) -> void:
	if not is_instance_valid(by) or not by.alive:
		by = Coop.nearest(global_position)
	Coop.tell(self, &"won", Coop.number(by))

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"won" and Coop.number((Game.level as Level).player) == value:
		cue.won()

func _physics_process(_delta: float) -> void:
	if Coop.guest or known():
		return
	match which:
		"arcade":
			var fight := get_node_or_null("../FightArcade") as EncounterZone
			if fight and fight.running:
				for e in fight._alive:
					if is_instance_valid(e) and not e.damaged.is_connected(_on_hit):
						e.damaged.connect(_on_hit)
		"golf":
			if not _frame:
				if not Coop.active:            # one player's railway has none
					return
				for room: RailwayPuzzle in get_parent().find_children("*", "RailwayPuzzle", true, false):
					_frame = room.frame
			elif _frame.held_by("Go") >= 0:
				_hand = Pair.by_slot(_frame.held_by("Go"))
		"lake":
			for p in Coop.players():
				var off := p.global_position - global_position
				if p.alive and not Game.in_combat() and Vector2(off.x, off.z).length() < 7.0 and absf(off.y) < 1.8 and p.motor.on_ground:
					Game.set_flag(LAKE)
					_won(p)
					return

func _on_hit(hit: Hit) -> void:
	if hit.source is Player:
		_hand = hit.source

func _process(delta: float) -> void:
	_coin.rotation.y += delta * 2.0

func _use(_player: Player) -> void:
	Game.set_flag(StringName("heights_token_" + which))
	HeightsParts.chirp(Game.level, "coin")
	Game.item_taken.emit(&"key", "Brass token")
	queue_free()
