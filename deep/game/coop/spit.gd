class_name CoopSpit extends Spit
# The guest's copy of something in the air. It looks the same and can be shot; the host has the
# one that burns.

func take_hit(hit: Hit) -> void:
	if not _popped:
		Coop.relay(self, hit)
		super(hit)

func _burst(_at: Vector3, _normal: Vector3) -> void:
	_popped = true
	queue_free()
