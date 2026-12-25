class_name MapWalk extends Node
# Notes four times a second which part of the level each player stands in. That is all the map costs while playing.

const EVERY := 0.25

var known: MapKnown
## What was on the sheet when it was last looked at.
var _drawn := PackedByteArray()
var _wait := 0.0

## For a level that has a plan, else null: the course has none.
static func begin(level: Level, state: Dictionary, zones: Dictionary) -> MapWalk:
	var plan := LevelPlan.of(level.level_id)
	if not plan:
		return null
	var walk := MapWalk.new()
	walk.known = MapKnown.from_state(plan, state)
	# The level's own list, so that it is always up to date.
	walk.known.zones = zones
	level.add_child(walk)
	return walk

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	for player in Coop.players():
		var patch := known.plan.patch_at(player.global_position)
		if patch >= 0 and not known.seen[patch]:
			known.walk(patch)

## Look again at which hidden places are found.
func refresh() -> void:
	var keys := {}
	for s: Secret in get_tree().get_nodes_in_group(&"secret"):
		if s.found:
			keys[s.save_key()] = true
	for i in known.found.size():
		known.found[i] = int(known.found[i] or keys.has(known.plan.secrets[i].key))

## {patch: true} for what was not on the sheet the last time.
func fresh() -> Dictionary:
	var out := {}
	for i in _drawn.size():
		if known.seen[i] and not _drawn[i]:
			out[i] = true
	_drawn = known.seen.duplicate()
	return out

## {level: MapKnown} of every place the player has been to, no further on than the chapter being played. On a replay the
## later ones stay away until the Eye opens again, as in the journal.
static func places() -> Dictionary:
	var out := {}
	var list := Game.chapters()
	for i in list.size():
		var id: StringName = list[i].id
		if out.has(id) or i > Game.step and not Game.flag(&"revealed"):
			continue
		var level := Game.level as Level
		if level and level.level_id == id and level.walked:
			out[id] = level.walked.known
		elif Game.level_states.has(String(id)) and LevelPlan.of(id):
			out[id] = MapKnown.from_state(LevelPlan.of(id), Game.level_states[String(id)])
	return out
