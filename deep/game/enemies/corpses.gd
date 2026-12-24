class_name Corpses
# Keeps a sensible number of bodies about; the oldest sink away first.

const LIMIT := 14
static var _bodies: Array[WeakRef] = []

static func add(body: Enemy) -> void:
	_bodies = _bodies.filter(func(r: WeakRef) -> bool: return r.get_ref() != null)
	_bodies.append(weakref(body))
	while _bodies.size() > LIMIT:
		var old: Enemy = _bodies.pop_front().get_ref()
		if old and old.is_inside_tree():
			var tween := old.create_tween()
			tween.tween_property(old.model, "position:y", -1.2, 2.5).set_delay(0.5)
			tween.tween_callback(old.queue_free)
