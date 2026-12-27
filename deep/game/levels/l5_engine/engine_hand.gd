class_name EngineHand extends Interactable
# The old scar on the shoulder of the heart. Nothing is gained by touching it but this.

@export var secret := ""

func _init() -> void:
	verb = "Rest your hand on the scar"
	hold_time = 1.2

func _use(player: Player) -> void:
	Coop.tell(self, &"laid")
	var found := Game.level.find_child(secret, true, false) as Secret
	if found and not found.found:
		found.call(&"_entered", player)

## With two, both see her light up under it.
func coop_told(_what: StringName, _value: Variant) -> void:
	var level := Game.level
	var heart: EngineHeart = level.find_child("TheHeart", true, false)
	heart.hand_at = use_point()
	Settings.rumble(0.25, 0.0, 0.5)
	enabled = false
	var t := create_tween()
	t.tween_property(heart, "hand", 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void: Sfx.play(&"warden_song", use_point(), -8.0, 0.55))
	t.tween_interval(6.0)
	t.tween_property(heart, "hand", 0.0, 5.0)
	t.tween_callback(func() -> void: enabled = true)
