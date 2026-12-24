extends Node
# No attack arrives in silence: every tell has a sound behind it.

func run() -> Array[String]:
	var bad: Array[String] = []
	for id: String in ["skitter", "host", "spitter", "stalker", "warden", "foreman", "brood"]:
		var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
		for p: Dictionary in e.get_property_list():
			var value: Variant = e.get(p.name) if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE else null
			if value is Attack:
				var sound: StringName = value.sound if value.sound else StringName(id + "_tell")
				if not Sfx.has(sound):
					bad.append("%s is announced by '%s', which is silent" % [value.clip, sound])
		if not Sfx.has(StringName(id + "_step")):
			bad.append("%s walks in silence" % id)
		e.free()
	for sound: StringName in [&"barrel_fuse", &"spit_fly", &"spawn_scrape"]:
		if not Sfx.has(sound):
			bad.append("'%s' is silent" % sound)
	return bad
