class_name HeightsToken extends Interactable
# One of the three brass tokens. Stays out of sight until the flag in `after` is set.

@export var which := "arcade"
@export var after := &""
var _coin: Node3D

func _ready() -> void:
	super()
	verb = "Take the token"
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
		queue_free()
		return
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
	visible = enabled

## It comes out where nobody is looking: heard once the puzzle's own music is over.
func _ring() -> void:
	await get_tree().create_timer(3.6, false).timeout
	HeightsParts.chirp(self, "coin")

func _process(delta: float) -> void:
	_coin.rotation.y += delta * 2.0

func _use(_player: Player) -> void:
	Game.set_flag(StringName("heights_token_" + which))
	HeightsParts.chirp(Game.level, "coin")
	Game.item_taken.emit(&"key", "Brass token")
	queue_free()
