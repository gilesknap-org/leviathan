extends CoopPiece
# How often each of the two fell in, for the certificate.

var falls: Array = [0, 0]

func state() -> Variant:
	return falls.duplicate()

func take(value: Variant, _now: bool) -> void:
	falls = (value as Array).duplicate()

func act(action: StringName, slot: int, _arg: Variant) -> void:
	if action == &"fell" and slot in [0, 1]:
		falls[slot] = mini(falls[slot] + 1, 999)

## Each machine catches its own player, so each reports its own.
func listen(to: FallCatcher) -> void:
	to.caught.connect(func(player: Player) -> void: ask(&"fell", Pair.slot_of(player)))
