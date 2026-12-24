class_name CoopScaling
# How a fight grows for two: more bodies and a wider mix, never simply more health.

const MORE := 1.5
## Never doubled: two of these at once is another fight altogether.
const SINGLE: Array[StringName] = [&"warden", &"stalker", &"foreman", &"brood", &"brute"]
## What joins a wave that already has enough of its own kind.
const COMPANY := {skitter = &"spitter", host = &"skitter", spitter = &"skitter"}
## A boss alone against two has this much more to lose.
const BOSS_HEALTH := 1.35

## Half as many again, rounded up. The extra ones are first more of the kind there are most of,
## then its usual company, and come spread through the wave rather than at the end.
static func wave(ids: Array[StringName], _zone: EncounterZone) -> Array[StringName]:
	var common: Array[StringName] = []
	for id in ids:
		if id not in SINGLE:
			common.append(id)
	if common.is_empty():
		return ids
	var out := ids.duplicate()
	var extra := ceili(common.size() * (MORE - 1.0))
	for i in extra:
		var like := common[(i * 2) % common.size()]
		var id: StringName = COMPANY.get(String(like), like) if i % 3 == 2 or (i == 0 and common.size() >= 4) else like
		if not ResourceLoader.exists("res://enemies/%s.tscn" % id):
			id = like
		out.insert(clampi((i + 1) * out.size() / (extra + 1), 1, out.size()), id)
	return out
