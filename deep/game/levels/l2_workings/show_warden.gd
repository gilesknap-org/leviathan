class_name ShowWarden extends Warden
# The one behind the grating. It has come for the small ones, and whoever is watching does not interest it.

func hostile_to(other: Node) -> bool:
	return other is Enemy and super(other)

func hostile_to_player() -> bool:
	return false
