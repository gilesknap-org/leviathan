class_name MapKnown
# How much of one level has been walked: what a map may show.

var plan: LevelPlan
## 1 for every patch of the plan that has been seen.
var seen := PackedByteArray()
## Names of the zones that were entered, as the level keeps them.
var zones := {}
## 1 for every hidden place that was found.
var found := PackedByteArray()

func _init(of: LevelPlan) -> void:
	plan = of
	seen.resize(plan.patches.size())
	found.resize(plan.secrets.size())

## What a level's saved state says. A save from before there was a map knows only which zones were entered: all of each is shown.
static func from_state(of: LevelPlan, state: Dictionary) -> MapKnown:
	var known := MapKnown.new(of)
	known.zones = state.get("zones", {})
	var items: Dictionary = state.get("items", {})
	for i in of.secrets.size():
		known.found[i] = int(items.has(of.secrets[i].key))
	if state.has("map"):
		known.read(str(state.map))
	else:
		known.enter_all()
	return known

## Whether a patch may be drawn. A hidden place is only there once it was found.
func shows(patch: int) -> bool:
	if patch < 0 or not seen[patch]:
		return false
	return not hides(patch)

## Whether a patch is a hidden place that nobody has found.
func hides(patch: int) -> bool:
	var secret: int = plan.patches[patch].secret
	return secret >= 0 and not found[secret]

## Somebody stands in this patch: it is seen, and so is the open floor beside it.
func walk(patch: int) -> void:
	seen[patch] = 1
	for other: int in plan.patches[patch].near:
		seen[other] = 1

## All of every zone entered, on the storeys that zone is really on. Not what takes a scramble: that would show roofs.
func enter_all() -> void:
	var area := {}
	for p: Dictionary in plan.patches:
		if not p.plain:
			continue
		var key := Vector2i(p.zone, p.storey)
		area[key] = area.get(key, 0.0) + p.area
	for i in plan.patches.size():
		var p: Dictionary = plan.patches[i]
		if p.zone < 0 or not p.plain or p.secret >= 0 and not found[p.secret] or not zones.has(plan.zones[p.zone].name):
			continue
		var most := 0.0
		for key: Vector2i in area:
			if key.x == p.zone:
				most = maxf(most, area[key])
		if area[Vector2i(p.zone, p.storey)] > most * 0.5:
			seen[i] = 1

## A spot in every patch seen: this outlives a new plan of the level, where the patches have other numbers.
func write() -> String:
	var out := PackedStringArray()
	for i in seen.size():
		if seen[i]:
			var at: Array = plan.patches[i].at
			out.append("%.1f,%.1f,%.1f" % at)
	return ";".join(out)

func read(text: String) -> void:
	for spot in text.split(";", false):
		var at := spot.split_floats(",")
		if at.size() == 3:
			var patch := plan.patch_at(Vector3(at[0], at[1] + 0.1, at[2]))
			if patch >= 0:
				seen[patch] = 1

## How much of the floor has been seen, 0 to 1.
func share() -> float:
	var all := 0.0
	var mine := 0.0
	for i in seen.size():
		var area: float = plan.patches[i].area
		all += area
		mine += area if shows(i) else 0.0
	return mine / maxf(all, 1.0)
